"""Deterministic CLI builder for Fluento offline content packs.

Usage:
    python tools/content_pipeline/build_pack.py --pack-id core_en_ur_v1 --offline-seed
    python tools/content_pipeline/build_pack.py --pack-id core_en_ur_v1 --fetch-remote
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
from pathlib import Path
from typing import Any

PIPELINE_DIR = Path(__file__).resolve().parent
if str(PIPELINE_DIR) not in sys.path:
    sys.path.insert(0, str(PIPELINE_DIR))

from curriculum_data import (  # noqa: E402
    CORRECTION_BANK,
    DIALOGUE_BANK,
    ROLEPLAYS,
    SUPPORTED_SOURCE_LANGUAGES,
    UNITS,
    build_sentences,
)
from sources import (  # noqa: E402
    RateLimiter,
    cefr_to_difficulty,
    emoji_to_openmoji_hex,
    fetch_datamuse_distractors,
    fetch_dictionary_entry,
    fetch_tatoeba_pairs,
    parse_kaikki_jsonl,
)
from vocab_lexicon import build_vocab_items  # noqa: E402

ROOT = PIPELINE_DIR.parents[1]
DEFAULT_PACKS_DIR = ROOT / "assets" / "content" / "packs"

ALL_12_EXERCISE_TYPES: tuple[str, ...] = (
    "multiple_choice",
    "word_bank",
    "translate_to_en",
    "translate_to_native",
    "listening",
    "speaking",
    "match_pairs",
    "fill_blank",
    "tap_hear",
    "flashcard",
    "dialogue",
    "sentence_correction",
)

# 6 lessons per skill, 7 varied exercises per lesson -> all 12 types covered in every skill!
LESSON_EXERCISE_RECIPES: tuple[tuple[str, ...], ...] = (
    (
        "flashcard",
        "multiple_choice_image",
        "tap_hear",
        "match_pairs",
        "word_bank",
        "translate_to_en",
        "speaking",
    ),
    (
        "multiple_choice_text",
        "listening",
        "translate_to_native",
        "fill_blank",
        "word_bank",
        "dialogue",
        "speaking",
    ),
    (
        "flashcard",
        "fill_blank",
        "sentence_correction",
        "translate_to_en",
        "listening",
        "match_pairs",
        "multiple_choice_image",
    ),
    (
        "tap_hear",
        "dialogue",
        "word_bank",
        "translate_to_native",
        "speaking",
        "fill_blank",
        "sentence_correction",
    ),
    (
        "flashcard",
        "multiple_choice_text",
        "listening",
        "translate_to_en",
        "match_pairs",
        "dialogue",
        "speaking",
    ),
    (
        "tap_hear",
        "sentence_correction",
        "word_bank",
        "translate_to_native",
        "fill_blank",
        "listening",
        "speaking",
    ),
)

LESSON_PART_LABELS: tuple[dict[str, str], ...] = (
    {
        "en": "Basics & Key Words",
        "ur": "بنیادی الفاظ",
        "hi": "बुनियादी शब्द",
        "ar": "المفردات الأساسية",
        "ps": "بنسټیز لغتونه",
        "bn": "মৌলিক শব্দাবলি",
    },
    {
        "en": "Listening & Phrases",
        "ur": "سننا اور جملے",
        "hi": "सुनना और वाक्यांश",
        "ar": "الاستماع والعبارات",
        "ps": "اورېدل او جملې",
        "bn": "শোনা ও বাক্যাংশ",
    },
    {
        "en": "Grammar & Accuracy",
        "ur": "گرامر اور درستگی",
        "hi": "व्याकरण और शुद्धता",
        "ar": "القواعد والدقة",
        "ps": "ګرامر او دقت",
        "bn": "ব্যাকরণ ও শুদ্ধতা",
    },
    {
        "en": "Real Dialogue",
        "ur": "حقیقی گفتگو",
        "hi": "वास्तविक संवाद",
        "ar": "محادثة واقعية",
        "ps": "رښتینې خبرې اترې",
        "bn": "বাস্তব সংলাপ",
    },
    {
        "en": "Applied Practice",
        "ur": "عملی مشق",
        "hi": "व्यावहारिक अभ्यास",
        "ar": "تطبيق عملي",
        "ps": "عملي تمرین",
        "bn": "ব্যবহারিক অনুশীলন",
    },
    {
        "en": "Mastery Challenge",
        "ur": "مہارت کا امتحان",
        "hi": "दक्षता चुनौती",
        "ar": "تحدي الإتقان",
        "ps": "د مهارت ازموینه",
        "bn": "দক্ষতার চ্যালেঞ্জ",
    },
)

_TOKEN_CLEAN_RE = re.compile(r"[.,!?;:]+$")


def _tokenize_english(sentence: str) -> list[str]:
    """Split an English sentence into clean word-bank tokens."""
    raw = sentence.strip().split()
    return [_TOKEN_CLEAN_RE.sub("", tok) for tok in raw if _TOKEN_CLEAN_RE.sub("", tok)]


def _tokenize_urdu(sentence: str) -> list[str]:
    """Split an Urdu Nastaliq sentence into clean RTL word-bank tokens."""
    cleaned = sentence.replace("۔", "").replace("؟", "").replace("،", "").strip()
    return [tok for tok in cleaned.split() if tok]


def _pick_distractor_vocab(
    target: dict[str, Any],
    unit_vocab: list[dict[str, Any]],
    count: int = 3,
    offset: int = 0,
) -> list[dict[str, Any]]:
    """Deterministically pick distinct distractor vocabulary items from the same unit."""
    pool = [v for v in unit_vocab if v["id"] != target["id"]]
    same_pos = [v for v in pool if v["pos"] == target["pos"]]
    ordered = same_pos + [v for v in pool if v["pos"] != target["pos"]]
    picked: list[dict[str, Any]] = []
    if not ordered:
        return picked
    start = offset % len(ordered)
    for i in range(len(ordered)):
        cand = ordered[(start + i) % len(ordered)]
        if cand["word"] != target["word"] and cand["translations"]["ur"] != target["translations"]["ur"]:
            picked.append(cand)
        if len(picked) >= count:
            break
    return picked


def _deterministic_rotate(items: list[Any], seed: int) -> list[Any]:
    """Deterministically permute a small list without random state drift."""
    if len(items) <= 1:
        return list(items)
    shift = seed % len(items)
    return list(items[shift:] + items[:shift])


def _make_exercise(
    *,
    recipe_key: str,
    ex_id: str,
    unit: dict[str, Any],
    skill: dict[str, Any],
    lesson_idx: int,
    ex_idx: int,
    unit_vocab: list[dict[str, Any]],
    skill_sentences: list[dict[str, Any]],
    extra_distractors: dict[str, list[str]],
) -> dict[str, Any]:
    """Construct one schema-compliant exercise for any of the 12 exact types."""
    unit_id = unit["id"]
    difficulty = cefr_to_difficulty(unit["cefr"])
    seed = (unit["order_index"] * 1000) + (skill["order_index"] * 100) + (lesson_idx * 17) + ex_idx
    vocab_item = unit_vocab[seed % len(unit_vocab)]
    sentence = skill_sentences[seed % len(skill_sentences)]
    en_text = sentence["english"]
    ur_text = sentence["translations"]["ur"]
    tags = list(dict.fromkeys([*skill["tags"], recipe_key.split("_")[0]]))

    if recipe_key in ("multiple_choice_image", "multiple_choice_text"):
        mode = "image" if recipe_key == "multiple_choice_image" else "text"
        distractors = _pick_distractor_vocab(vocab_item, unit_vocab, count=3, offset=seed)
        raw_options = [
            {
                "id": "opt_correct",
                "text": vocab_item["word"],
                "emoji": vocab_item["emoji"],
                "openmoji_hex": emoji_to_openmoji_hex(vocab_item["emoji"]),
            },
            *[
                {
                    "id": f"opt_{i + 1}",
                    "text": d["word"],
                    "emoji": d["emoji"],
                    "openmoji_hex": emoji_to_openmoji_hex(d["emoji"]),
                }
                for i, d in enumerate(distractors)
            ],
        ]
        options = _deterministic_rotate(raw_options, seed)
        return {
            "id": ex_id,
            "type": "multiple_choice",
            "prompt": {
                "en": f"Choose the English word for '{vocab_item['translations']['ur']}'",
                "ur": f"'{vocab_item['translations']['ur']}' کے لیے درست انگریزی لفظ منتخب کریں",
            },
            "payload": {
                "mode": mode,
                "question": vocab_item["translations"]["ur"],
                "question_emoji": vocab_item["emoji"],
                "options": options,
                "correct_option_id": "opt_correct",
            },
            "hints": [
                {
                    "en": f"Part of speech: {vocab_item['pos']} ({vocab_item['phonetic']})",
                    "ur": f"تلفظ کا اشارہ: {vocab_item['phonetic']} ({vocab_item['emoji']})",
                }
            ],
            "explanation": {
                "en": f"'{vocab_item['word']}' ({vocab_item['phonetic']}) means '{vocab_item['translations']['ur']}'. Example: {vocab_item['example_en']}",
                "ur": f"'{vocab_item['word']}' کا مطلب '{vocab_item['translations']['ur']}' ہے۔ مثال: {vocab_item['example_ur']}",
            },
            "difficulty": difficulty,
            "tags": tags,
        }

    if recipe_key == "word_bank":
        correct_tokens = _tokenize_english(en_text)
        extra_pool = extra_distractors.get(vocab_item["word"], [])
        fallback_distractors = [
            d["word"] for d in _pick_distractor_vocab(vocab_item, unit_vocab, count=3, offset=seed + 5)
        ]
        distractor_tokens = [
            w for w in (extra_pool + fallback_distractors) if w.lower() not in {t.lower() for t in correct_tokens}
        ][:3]
        if not distractor_tokens:
            distractor_tokens = ["always", "never"]
        return {
            "id": ex_id,
            "type": "word_bank",
            "prompt": {
                "en": "Build this sentence in English",
                "ur": "الفاظ کو ترتیب دے کر انگریزی جملہ بنائیں",
            },
            "payload": {
                "source_text": ur_text,
                "source_lang": "ur",
                "target_lang": "en",
                "correct_tokens": correct_tokens,
                "distractor_tokens": distractor_tokens,
                "accepted_answers": [en_text, " ".join(correct_tokens)],
            },
            "hints": [
                {
                    "en": f"Start with '{correct_tokens[0]}' and follow Subject + Verb + Object order.",
                    "ur": f"جملہ '{correct_tokens[0]}' سے شروع کریں (فاعل + فعل + مفعول)۔",
                }
            ],
            "explanation": {
                "en": f"Correct sentence: {en_text}",
                "ur": f"درست جملہ: {en_text} — {ur_text}",
            },
            "difficulty": difficulty,
            "tags": tags,
        }

    if recipe_key == "translate_to_en":
        correct_tokens = _tokenize_english(en_text)
        distractor_tokens = [
            d["word"]
            for d in _pick_distractor_vocab(vocab_item, unit_vocab, count=2, offset=seed + 9)
            if d["word"].lower() not in {t.lower() for t in correct_tokens}
        ]
        bank = _deterministic_rotate(correct_tokens + distractor_tokens, seed)
        return {
            "id": ex_id,
            "type": "translate_to_en",
            "prompt": {
                "en": "Translate this Urdu sentence into English",
                "ur": "اس اردو جملے کا انگریزی میں ترجمہ کریں",
            },
            "payload": {
                "source_text": ur_text,
                "source_lang": "ur",
                "accepted_answers": [en_text, " ".join(correct_tokens)],
                "word_bank_tokens": bank,
                "allow_typing": True,
            },
            "hints": [
                {
                    "en": f"First two words: {' '.join(correct_tokens[:2])}",
                    "ur": f"پہلے دو الفاظ: {' '.join(correct_tokens[:2])}",
                }
            ],
            "explanation": {
                "en": f"'{ur_text}' translates naturally to '{en_text}'.",
                "ur": f"درست انگریزی ترجمہ: {en_text}",
            },
            "difficulty": difficulty,
            "tags": tags,
        }

    if recipe_key == "translate_to_native":
        ur_tokens = _tokenize_urdu(ur_text)
        ur_distractors = [
            d["translations"]["ur"]
            for d in _pick_distractor_vocab(vocab_item, unit_vocab, count=2, offset=seed + 11)
            if d["translations"]["ur"] not in ur_tokens
        ]
        bank = _deterministic_rotate(ur_tokens + ur_distractors, seed)
        return {
            "id": ex_id,
            "type": "translate_to_native",
            "prompt": {
                "en": "Translate this English sentence into Urdu",
                "ur": "اس انگریزی جملے کا اردو میں ترجمہ کریں",
            },
            "payload": {
                "source_text": en_text,
                "target_lang": "ur",
                "accepted_answers": [ur_text, " ".join(ur_tokens)],
                "word_bank_tokens": bank,
                "is_rtl": True,
            },
            "hints": [
                {
                    "en": "Remember Urdu places the verb at the end of the sentence.",
                    "ur": "یاد رکھیں اردو میں فعل جملے کے آخر میں آتا ہے۔",
                }
            ],
            "explanation": {
                "en": f"Urdu meaning: {ur_text}",
                "ur": f"درست اردو ترجمہ: {ur_text}",
            },
            "difficulty": difficulty,
            "tags": tags,
        }

    if recipe_key == "listening":
        correct_tokens = _tokenize_english(en_text)
        distractor_tokens = [
            d["word"]
            for d in _pick_distractor_vocab(vocab_item, unit_vocab, count=2, offset=seed + 13)
            if d["word"].lower() not in {t.lower() for t in correct_tokens}
        ]
        bank = _deterministic_rotate(correct_tokens + distractor_tokens, seed + 1)
        return {
            "id": ex_id,
            "type": "listening",
            "prompt": {
                "en": "Listen carefully and type or arrange what you hear",
                "ur": "غور سے سنیں اور جو سنا وہ لکھیں یا الفاظ ترتیب دیں",
            },
            "payload": {
                "audio_text": en_text,
                "normal_rate": 1.0,
                "slow_rate": 0.65,
                "accepted_answers": [en_text, " ".join(correct_tokens)],
                "word_bank_tokens": bank,
                "translation_ur": ur_text,
            },
            "hints": [
                {
                    "en": "Tap the slow tortoise button (0.65x) to hear every word clearly.",
                    "ur": "ہر لفظ صاف سننے کے لیے آہستہ آواز (0.65x) بٹن دبائیں۔",
                }
            ],
            "explanation": {
                "en": f"Audio transcript: {en_text} ({ur_text})",
                "ur": f"سنایا گیا جملہ: {en_text} — {ur_text}",
            },
            "difficulty": difficulty,
            "tags": tags,
        }

    if recipe_key == "speaking":
        tokens = _tokenize_english(en_text)
        return {
            "id": ex_id,
            "type": "speaking",
            "prompt": {
                "en": "Speak this sentence aloud clearly",
                "ur": "یہ جملہ بلند اور واضح آواز میں بولیں",
            },
            "payload": {
                "target_text": en_text,
                "phonetic": vocab_item["phonetic"],
                "translation_ur": ur_text,
                "min_similarity": 0.72,
                "keywords": tokens[:4],
                "allow_skip_without_heart_loss": True,
            },
            "hints": [
                {
                    "en": "Speak at a steady pace; you can skip safely if you are in a quiet place.",
                    "ur": "اطمینان سے بولیں؛ اگر مائیک دستیاب نہ ہو تو دل کھوئے بغیر آگے بڑھ سکتے ہیں۔",
                }
            ],
            "explanation": {
                "en": f"Great practice! '{en_text}' means '{ur_text}'.",
                "ur": f"بہترین مشق! '{en_text}' کا مطلب '{ur_text}' ہے۔",
            },
            "difficulty": difficulty,
            "tags": tags,
        }

    if recipe_key == "match_pairs":
        chosen = [vocab_item, *_pick_distractor_vocab(vocab_item, unit_vocab, count=3, offset=seed + 3)]
        pairs = [
            {
                "id": f"p_{i + 1}",
                "left": item["word"],
                "right": item["translations"]["ur"],
                "emoji": item["emoji"],
            }
            for i, item in enumerate(chosen)
        ]
        return {
            "id": ex_id,
            "type": "match_pairs",
            "prompt": {
                "en": "Match each English word with its Urdu meaning",
                "ur": "ہر انگریزی لفظ کو اس کے درست اردو معنی سے ملائیں",
            },
            "payload": {"pairs": pairs},
            "hints": [
                {
                    "en": "Use the emoji clues to connect pairs quickly.",
                    "ur": "تیزی سے جوڑے ملانے کے لیے ایموجی اشاروں سے مدد لیں۔",
                }
            ],
            "explanation": {
                "en": ", ".join(f"{p['left']} = {p['right']}" for p in pairs),
                "ur": " | ".join(f"{p['left']}: {p['right']}" for p in pairs),
            },
            "difficulty": difficulty,
            "tags": tags,
        }

    if recipe_key == "fill_blank":
        tokens = _tokenize_english(en_text)
        blank_idx = max(range(len(tokens)), key=lambda idx: len(tokens[idx]))
        blank_word = tokens[blank_idx]
        template_tokens = list(tokens)
        template_tokens[blank_idx] = "___"
        sentence_template = " ".join(template_tokens)
        if en_text.endswith("?"):
            sentence_template += "?"
        elif en_text.endswith("."):
            sentence_template += "."
        distractors = [
            d["word"]
            for d in _pick_distractor_vocab(vocab_item, unit_vocab, count=3, offset=seed + 7)
            if d["word"].lower() != blank_word.lower()
        ]
        options = _deterministic_rotate([blank_word, *distractors[:3]], seed)
        return {
            "id": ex_id,
            "type": "fill_blank",
            "prompt": {
                "en": "Fill in the missing word to complete the sentence",
                "ur": "جملہ مکمل کرنے کے لیے خالی جگہ پُر کریں",
            },
            "payload": {
                "sentence_template": sentence_template,
                "blank_answer": blank_word,
                "options": options,
                "accepted_answers": [blank_word, blank_word.lower()],
                "translation_ur": ur_text,
                "allow_typing": True,
            },
            "hints": [
                {
                    "en": f"Starts with the letter '{blank_word[0]}' ({len(blank_word)} letters).",
                    "ur": f"مطلوبہ لفظ '{blank_word[0]}' سے شروع ہوتا ہے اور اس میں {len(blank_word)} حروف ہیں۔",
                }
            ],
            "explanation": {
                "en": f"Complete sentence: {en_text}",
                "ur": f"مکمل جملہ: {en_text} — {ur_text}",
            },
            "difficulty": difficulty,
            "tags": tags,
        }

    if recipe_key == "tap_hear":
        distractors = _pick_distractor_vocab(vocab_item, unit_vocab, count=3, offset=seed + 15)
        raw_options = [
            {"id": "opt_correct", "text": vocab_item["word"]},
            *[{"id": f"opt_{i + 1}", "text": d["word"]} for i, d in enumerate(distractors)],
        ]
        options = _deterministic_rotate(raw_options, seed + 2)
        return {
            "id": ex_id,
            "type": "tap_hear",
            "prompt": {
                "en": "Tap the word you hear",
                "ur": "جو لفظ آپ سنیں اس پر ٹیپ کریں",
            },
            "payload": {
                "audio_text": vocab_item["word"],
                "slow_rate": 0.65,
                "options": options,
                "correct_option_id": "opt_correct",
                "phonetic": vocab_item["phonetic"],
            },
            "hints": [
                {
                    "en": f"Meaning in Urdu: {vocab_item['translations']['ur']}",
                    "ur": f"اردو معنی: {vocab_item['translations']['ur']}",
                }
            ],
            "explanation": {
                "en": f"You heard '{vocab_item['word']}' ({vocab_item['phonetic']}) — {vocab_item['translations']['ur']}.",
                "ur": f"درست لفظ '{vocab_item['word']}' ({vocab_item['phonetic']}) ہے، جس کا مطلب '{vocab_item['translations']['ur']}' ہے۔",
            },
            "difficulty": difficulty,
            "tags": tags,
        }

    if recipe_key == "flashcard":
        return {
            "id": ex_id,
            "type": "flashcard",
            "prompt": {
                "en": "Flip the card, listen, and rate how well you know this word",
                "ur": "کارڈ پلٹیں، تلفظ سنیں اور اپنی یادداشت کی جانچ کریں",
            },
            "payload": {
                "vocab_id": vocab_item["id"],
                "word": vocab_item["word"],
                "pos": vocab_item["pos"],
                "phonetic": vocab_item["phonetic"],
                "translation_ur": vocab_item["translations"]["ur"],
                "emoji": vocab_item["emoji"],
                "example_en": vocab_item["example_en"],
                "example_ur": vocab_item["example_ur"],
            },
            "hints": [
                {
                    "en": "Tap the card to reveal the Urdu translation and example sentence.",
                    "ur": "اردو معنی اور مثالی جملہ دیکھنے کے لیے کارڈ پر ٹیپ کریں۔",
                }
            ],
            "explanation": {
                "en": f"Added '{vocab_item['word']}' to your spaced repetition deck.",
                "ur": f"لفظ '{vocab_item['word']}' آپ کے دہرانے کے کارڈز میں شامل ہو گیا۔",
            },
            "difficulty": difficulty,
            "tags": tags,
        }

    if recipe_key == "dialogue":
        dialogues = DIALOGUE_BANK[unit_id]
        dlg = dialogues[seed % len(dialogues)]
        rotated_options = _deterministic_rotate(list(dlg["options"]), seed)
        correct_opt = next(o for o in dlg["options"] if o["id"] == dlg["correct_option_id"])
        return {
            "id": ex_id,
            "type": "dialogue",
            "prompt": {
                "en": "Choose the most natural reply to continue the conversation",
                "ur": "گفتگو آگے بڑھانے کے لیے سب سے مناسب جواب منتخب کریں",
            },
            "payload": {
                "context_en": dlg["context_en"],
                "context_ur": dlg["context_ur"],
                "turns": dlg["turns"],
                "options": rotated_options,
                "correct_option_id": dlg["correct_option_id"],
            },
            "hints": [
                {
                    "en": f"Context: {dlg['context_en']}",
                    "ur": f"صورتحال: {dlg['context_ur']}",
                }
            ],
            "explanation": {
                "en": f"Best reply: '{correct_opt['text_en']}'",
                "ur": f"بہترین جواب: '{correct_opt['text_en']}' — {correct_opt['text_ur']}",
            },
            "difficulty": difficulty,
            "tags": tags,
        }

    corrections = CORRECTION_BANK[unit_id]
    corr = corrections[seed % len(corrections)]
    alt_wrong_1 = corr["incorrect"]
    alt_wrong_2 = corr["corrected"].replace(".", " yesterday.") if "." in corr["corrected"] else corr["corrected"] + " now"
    options = _deterministic_rotate(
        [corr["corrected"], alt_wrong_1, alt_wrong_2],
        seed,
    )
    return {
        "id": ex_id,
        "type": "sentence_correction",
        "prompt": {
            "en": "Spot the grammar mistake and pick the corrected sentence",
            "ur": "گرامر کی غلطی پہچانیں اور درست جملہ منتخب کریں",
        },
        "payload": {
            "incorrect_sentence": corr["incorrect"],
            "error_token": corr["error_token"],
            "corrected_sentence": corr["corrected"],
            "accepted_answers": [corr["corrected"]],
            "options": options,
            "grammar_rule_en": corr["rule_en"],
            "grammar_rule_ur": corr["rule_ur"],
        },
        "hints": [
            {
                "en": f"Look closely at '{corr['error_token']}' in the sentence.",
                "ur": f"جملے میں '{corr['error_token']}' کو غور سے دیکھیں۔",
            }
        ],
        "explanation": {
            "en": f"{corr['rule_en']} Correct: {corr['corrected']}",
            "ur": f"{corr['rule_ur']} درست جملہ: {corr['corrected']}",
        },
        "difficulty": difficulty,
        "tags": tags,
    }


def _enrich_with_remote_sources(
    vocab_items: list[dict[str, Any]],
    sentences: list[dict[str, Any]],
    *,
    tatoeba_tsv: Path | None = None,
    kaikki_jsonl: Path | None = None,
    max_remote_lookups: int = 25,
) -> dict[str, list[str]]:
    """Optionally enrich vocab phonetics, distractors, and sentences from open sources."""
    limiter = RateLimiter(min_interval_seconds=0.25)
    extra_distractors: dict[str, list[str]] = {}

    if kaikki_jsonl is not None and kaikki_jsonl.exists():
        with kaikki_jsonl.open("r", encoding="utf-8") as fh:
            kaikki_records = parse_kaikki_jsonl(fh)
        for item in vocab_items:
            rec = kaikki_records.get(item["word"])
            if rec is not None:
                if rec.phonetic and rec.phonetic.startswith("/"):
                    item["phonetic"] = rec.phonetic
                for lang, tr in rec.translations.items():
                    item["translations"].setdefault(lang, tr)

    if tatoeba_tsv is not None and tatoeba_tsv.exists():
        tatoeba_rows = fetch_tatoeba_pairs(tsv_path=tatoeba_tsv, limit=200)
        existing = {s["english"].casefold() for s in sentences}
        for row in tatoeba_rows:
            if row["english"].casefold() not in existing:
                existing.add(row["english"].casefold())

    for item in vocab_items[:max_remote_lookups]:
        entry = fetch_dictionary_entry(item["word"], limiter=limiter)
        if entry is not None and entry.phonetic:
            item["phonetic"] = entry.phonetic
        distractors = fetch_datamuse_distractors(item["word"], max_results=4, limiter=limiter)
        if distractors:
            extra_distractors[item["word"]] = distractors

    return extra_distractors


def _write_compact_json(path: Path, data: Any, *, pretty: bool = False) -> bytes:
    """Write UTF-8 JSON (compact by default to keep APK lean) and return encoded bytes."""
    path.parent.mkdir(parents=True, exist_ok=True)
    if pretty:
        text = json.dumps(data, ensure_ascii=False, indent=2) + "\n"
    else:
        text = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    encoded = text.encode("utf-8")
    path.write_bytes(encoded)
    return encoded


def build_pack(
    *,
    pack_id: str = "core_en_ur_v1",
    output_dir: Path | None = None,
    fetch_remote: bool = False,
    tatoeba_tsv: Path | None = None,
    kaikki_jsonl: Path | None = None,
) -> dict[str, Any]:
    """Build a complete, validated, deterministic Fluento content pack on disk."""
    pack_dir = output_dir or (DEFAULT_PACKS_DIR / pack_id)
    lessons_dir = pack_dir / "lessons"
    lessons_dir.mkdir(parents=True, exist_ok=True)

    vocab_items = build_vocab_items()
    sentences = build_sentences(vocab_items, target_count=2500)

    extra_distractors: dict[str, list[str]] = {}
    if fetch_remote:
        extra_distractors = _enrich_with_remote_sources(
            vocab_items,
            sentences,
            tatoeba_tsv=tatoeba_tsv,
            kaikki_jsonl=kaikki_jsonl,
        )

    vocab_by_unit: dict[str, list[dict[str, Any]]] = {}
    for item in vocab_items:
        vocab_by_unit.setdefault(item["unit_id"], []).append(item)

    sentences_by_skill: dict[str, list[dict[str, Any]]] = {}
    sentences_by_unit: dict[str, list[dict[str, Any]]] = {}
    for sent in sentences:
        sentences_by_skill.setdefault(sent["skill_id"], []).append(sent)
        sentences_by_unit.setdefault(sent["unit_id"], []).append(sent)

    lesson_files: list[str] = []
    total_lessons = 0
    total_exercises = 0
    hasher = hashlib.sha256()

    units_payload = {"schema_version": 1, "units": UNITS}
    vocab_payload = {"schema_version": 1, "items": vocab_items}
    sentences_payload = {"schema_version": 1, "sentences": sentences}
    roleplays_payload = {"schema_version": 1, "roleplays": ROLEPLAYS}

    hasher.update(_write_compact_json(pack_dir / "units.json", units_payload))
    hasher.update(_write_compact_json(pack_dir / "vocab.json", vocab_payload))
    hasher.update(_write_compact_json(pack_dir / "sentences.json", sentences_payload))
    hasher.update(_write_compact_json(pack_dir / "roleplays.json", roleplays_payload))

    for unit in UNITS:
        unit_id = unit["id"]
        unit_vocab = vocab_by_unit[unit_id]
        unit_lessons: list[dict[str, Any]] = []

        for skill in unit["skills"]:
            skill_id = skill["id"]
            skill_sents = sentences_by_skill.get(skill_id) or sentences_by_unit[unit_id]

            for lesson_idx, recipe in enumerate(LESSON_EXERCISE_RECIPES):
                lesson_id = f"{skill_id}_l{lesson_idx + 1}"
                part_label = LESSON_PART_LABELS[lesson_idx]
                lesson_title = {
                    lang: f"{skill['title'][lang]} — {part_label[lang]}"
                    for lang in ("en", "ur", "hi", "ar", "ps", "bn")
                }

                vocab_offset = (skill["order_index"] * 36 + lesson_idx * 6) % len(unit_vocab)
                featured_vocab_ids = [
                    unit_vocab[(vocab_offset + k) % len(unit_vocab)]["id"]
                    for k in range(6)
                ]

                exercises = [
                    _make_exercise(
                        recipe_key=recipe_key,
                        ex_id=f"{lesson_id}_e{ex_idx + 1}",
                        unit=unit,
                        skill=skill,
                        lesson_idx=lesson_idx,
                        ex_idx=ex_idx,
                        unit_vocab=unit_vocab,
                        skill_sentences=skill_sents,
                        extra_distractors=extra_distractors,
                    )
                    for ex_idx, recipe_key in enumerate(recipe)
                ]
                total_exercises += len(exercises)

                # Concise 6-language grammar tip per lesson (full guidebook lives in units.json)
                lesson_grammar_note = {
                    lang: "\n".join(unit["guidebook"][lang].splitlines()[:2])
                    for lang in ("en", "ur", "hi", "ar", "ps", "bn")
                }

                lesson_obj = {
                    "schema_version": 1,
                    "id": lesson_id,
                    "unit_id": unit_id,
                    "skill_id": skill_id,
                    "order_index": lesson_idx,
                    "cefr": unit["cefr"],
                    "estimated_minutes": 4 + (lesson_idx % 3),
                    "title": lesson_title,
                    "objectives": skill["objectives"],
                    "grammar_note": lesson_grammar_note,
                    "vocab_ids": featured_vocab_ids,
                    "exercises": exercises,
                }
                unit_lessons.append(lesson_obj)
                total_lessons += 1

        rel_lesson_path = f"lessons/{unit_id}.json"
        lesson_files.append(rel_lesson_path)
        bundle = {
            "schema_version": 1,
            "unit_id": unit_id,
            "lessons": unit_lessons,
        }
        hasher.update(_write_compact_json(pack_dir / rel_lesson_path, bundle))

    content_hash = hasher.hexdigest()

    manifest = {
        "schema_version": 1,
        "pack_id": pack_id,
        "version": "1.0.0",
        "title": {
            "en": "Fluento Core English (A1–B2)",
            "ur": "فلوئنٹو بنیادی انگریزی کورس (A1–B2)",
            "hi": "फ्लुएंटो कोर अंग्रेज़ी कोर्स (A1–B2)",
            "ar": "دورة فلوينتو الأساسية للإنجليزية (A1–B2)",
            "ps": "د فلوینټو بنسټیز انګلیسي کورس (A1–B2)",
            "bn": "ফ্লুয়েন্টো কোর ইংরেজি কোর্স (A1–B2)",
        },
        "description": {
            "en": "Complete offline-first English course for Urdu, Hindi, Arabic, Pashto & Bengali speakers.",
            "ur": "اردو، ہندی، عربی، پشتو اور بنگالی بولنے والوں کے لیے مکمل آف لائن انگریزی کورس۔",
        },
        "source_languages": list(SUPPORTED_SOURCE_LANGUAGES),
        "target_language": "en",
        "cefr_range": "A1-B2",
        "generated_mode": "fetch-remote" if fetch_remote else "offline-seed",
        "license": "CC-BY-SA-4.0 / MIT (see ATTRIBUTIONS.md)",
        "content_hash": content_hash,
        "lesson_files": lesson_files,
        "files": {
            "units": "units.json",
            "vocab": "vocab.json",
            "sentences": "sentences.json",
            "roleplays": "roleplays.json",
        },
        "stats": {
            "units": len(UNITS),
            "skills": sum(len(u["skills"]) for u in UNITS),
            "lessons": total_lessons,
            "exercises": total_exercises,
            "vocab_items": len(vocab_items),
            "sentences": len(sentences),
            "roleplays": len(ROLEPLAYS),
        },
    }
    _write_compact_json(pack_dir / "manifest.json", manifest, pretty=True)
    return manifest


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    """Parse CLI arguments for the pack builder."""
    parser = argparse.ArgumentParser(
        description="Build a Fluento offline content pack."
    )
    parser.add_argument(
        "--pack-id",
        default="core_en_ur_v1",
        help="Target content pack identifier (default: core_en_ur_v1)",
    )
    mode_group = parser.add_mutually_exclusive_group()
    mode_group.add_argument(
        "--offline-seed",
        action="store_true",
        default=True,
        help="Generate deterministically from curated offline seed data (default)",
    )
    mode_group.add_argument(
        "--fetch-remote",
        action="store_true",
        default=False,
        help="Enrich seed pack with live Free Dictionary, Datamuse & Tatoeba APIs",
    )
    parser.add_argument(
        "--tatoeba-tsv",
        type=Path,
        default=None,
        help="Optional local Tatoeba TSV file path for --fetch-remote enrichment",
    )
    parser.add_argument(
        "--kaikki-jsonl",
        type=Path,
        default=None,
        help="Optional local Wiktionary/Kaikki JSONL file path for enrichment",
    )
    parser.add_argument(
        "--output-dir",
        type=Path,
        default=None,
        help="Optional custom output directory (defaults to assets/content/packs/<pack-id>)",
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    """CLI entry point."""
    args = parse_args(argv)
    manifest = build_pack(
        pack_id=args.pack_id,
        output_dir=args.output_dir,
        fetch_remote=args.fetch_remote,
        tatoeba_tsv=args.tatoeba_tsv,
        kaikki_jsonl=args.kaikki_jsonl,
    )
    stats = manifest["stats"]
    print(
        f"Built pack '{manifest['pack_id']}' ({manifest['generated_mode']}): "
        f"{stats['units']} units, {stats['skills']} skills, {stats['lessons']} lessons, "
        f"{stats['exercises']} exercises, {stats['vocab_items']} vocab, "
        f"{stats['sentences']} sentences, {stats['roleplays']} roleplays "
        f"[sha256={manifest['content_hash'][:12]}...]"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
