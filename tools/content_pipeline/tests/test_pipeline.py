"""Unit and integration tests for the Fluento Python content pipeline."""

from __future__ import annotations

import json
import sys
from pathlib import Path

import pytest
import requests

PIPELINE_DIR = Path(__file__).resolve().parents[1]
if str(PIPELINE_DIR) not in sys.path:
    sys.path.insert(0, str(PIPELINE_DIR))

from build_pack import ALL_12_EXERCISE_TYPES, build_pack  # noqa: E402
from sources import (  # noqa: E402
    count_english_words,
    deduplicate_sentences,
    emoji_to_openmoji_hex,
    estimate_sentence_difficulty,
    fetch_datamuse_distractors,
    fetch_dictionary_entry,
    frequency_to_cefr,
    parse_kaikki_jsonl,
    parse_tatoeba_tsv,
)
from validate_packs import PACKS_DIR, validate_pack  # noqa: E402


def test_frequency_to_cefr_bands() -> None:
    """Frequency rank maps cleanly to A1, A2, B1, B2 bands."""
    assert frequency_to_cefr(1) == "A1"
    assert frequency_to_cefr(400) == "A1"
    assert frequency_to_cefr(401) == "A2"
    assert frequency_to_cefr(800) == "A2"
    assert frequency_to_cefr(801) == "B1"
    assert frequency_to_cefr(1050) == "B1"
    assert frequency_to_cefr(1051) == "B2"
    assert frequency_to_cefr(1200) == "B2"


def test_sentence_deduplication_and_word_count_bounds() -> None:
    """Deduplication removes duplicates and enforces 3..12 English word bounds."""
    rows = [
        {"english": "Too short", "translations": {"ur": "بہت مختصر"}},
        {"english": "Good morning my friend.", "translations": {"ur": "صبح بخیر میرے دوست۔"}},
        {"english": "good morning   my friend.", "translations": {"ur": "صبح بخیر میرے دوست۔"}},
        {
            "english": "This sentence has way too many words so it must be filtered out completely.",
            "translations": {"ur": "یہ جملہ بہت طویل ہے۔"},
        },
        {"english": "Missing Urdu translation.", "translations": {"ur": ""}},
    ]
    cleaned = deduplicate_sentences(rows, min_words=3, max_words=12)
    assert len(cleaned) == 1
    assert cleaned[0]["english"] == "Good morning my friend."


def test_tatoeba_tsv_parser() -> None:
    """Tatoeba TSV parser handles 4-col and 2-col formats and filters cleanly."""
    lines = [
        "# comment line",
        "101\tGood morning, how are you?\t201\tصبح بخیر، آپ کیسے ہیں؟",
        "102\tgood morning, how are you?\t202\tصبح بخیر، آپ کیسے ہیں؟",
        "I drink hot tea daily.\tمیں روزانہ گرم چائے پیتا ہوں۔",
        "Hi.\tسلام۔",
    ]
    parsed = parse_tatoeba_tsv(lines)
    assert len(parsed) == 2
    assert parsed[0]["source"] == "tatoeba"
    assert all(3 <= count_english_words(r["english"]) <= 12 for r in parsed)


def test_kaikki_jsonl_parser() -> None:
    """Kaikki JSONL parser extracts IPA, POS, inflections, and 5 target languages."""
    sample_line = json.dumps(
        {
            "lang_code": "en",
            "word": "water",
            "pos": "noun",
            "sounds": [{"ipa": "/ˈwɔːtər/"}],
            "forms": [{"form": "waters"}],
            "translations": [
                {"code": "ur", "word": "پانی"},
                {"code": "hi", "word": "पानी"},
                {"code": "ar", "word": "ماء"},
                {"code": "ps", "word": "اوبه"},
                {"code": "bn", "word": "পানি"},
            ],
        }
    )
    records = parse_kaikki_jsonl([sample_line, "not-json"])
    assert "water" in records
    rec = records["water"]
    assert rec.phonetic == "/ˈwɔːtər/"
    assert rec.pos == "noun"
    assert rec.translations["ur"] == "پانی"
    assert rec.translations["bn"] == "পানি"
    assert "waters" in rec.inflections


def test_estimate_sentence_difficulty_and_openmoji() -> None:
    """Sentence difficulty scales with frequency rank and OpenMoji hex skips VS16."""
    freq_map = {"i": 1, "am": 2, "fine": 100, "methodology": 1150, "consensus": 1180}
    cefr_easy, diff_easy = estimate_sentence_difficulty("I am fine.", freq_map)
    cefr_hard, diff_hard = estimate_sentence_difficulty(
        "Our analytical methodology achieved consensus across stakeholders.",
        freq_map,
    )
    assert cefr_easy == "A1" and diff_easy == 1
    assert cefr_hard == "B2" and diff_hard == 4
    assert emoji_to_openmoji_hex("✈️") == "2708"


def test_remote_fetchers_degrade_gracefully_offline(monkeypatch: pytest.MonkeyPatch) -> None:
    """Remote fetchers never crash when network calls fail."""

    def _boom(*_args: object, **_kwargs: object) -> object:
        raise requests.ConnectionError("offline")

    monkeypatch.setattr(requests.Session, "get", _boom)
    assert fetch_dictionary_entry("hello") is None
    assert fetch_datamuse_distractors("hello") == []


def test_deterministic_pack_generation(tmp_path: Path) -> None:
    """Two offline builds produce identical SHA-256 content hashes and pass validation."""
    out_a = tmp_path / "run_a"
    out_b = tmp_path / "run_b"

    manifest_a = build_pack(pack_id="core_en_ur_v1", output_dir=out_a, fetch_remote=False)
    manifest_b = build_pack(pack_id="core_en_ur_v1", output_dir=out_b, fetch_remote=False)

    assert manifest_a["content_hash"] == manifest_b["content_hash"]
    assert validate_pack(out_a) == []
    assert manifest_a["stats"]["units"] == 6
    assert manifest_a["stats"]["skills"] == 30
    assert manifest_a["stats"]["lessons"] == 180
    assert manifest_a["stats"]["vocab_items"] == 1200
    assert manifest_a["stats"]["sentences"] == 2500
    assert manifest_a["stats"]["roleplays"] == 6


def test_bundled_core_pack_meets_all_v1_targets() -> None:
    """Bundled core_en_ur_v1 pack meets volume, exercise variety, and APK size budgets."""
    pack_dir = PACKS_DIR / "core_en_ur_v1"
    assert (pack_dir / "manifest.json").exists(), "Run build_pack.py before testing bundled pack"
    assert validate_pack(pack_dir) == []

    manifest = json.loads((pack_dir / "manifest.json").read_text(encoding="utf-8"))
    assert manifest["stats"]["units"] == 6
    assert manifest["stats"]["skills"] == 30
    assert manifest["stats"]["lessons"] == 180
    assert manifest["stats"]["vocab_items"] == 1200
    assert manifest["stats"]["sentences"] == 2500
    assert manifest["stats"]["roleplays"] == 6

    # Verify Unit 1 Lessons 1-6 (Skill 1) already expose ALL 12 exercise types
    u1_bundle = json.loads((pack_dir / "lessons" / "unit_1.json").read_text(encoding="utf-8"))
    u1_s1_lessons = [ls for ls in u1_bundle["lessons"] if ls["skill_id"] == "u1_s1"]
    assert len(u1_s1_lessons) == 6
    u1_s1_types = {ex["type"] for ls in u1_s1_lessons for ex in ls["exercises"]}
    assert u1_s1_types == set(ALL_12_EXERCISE_TYPES)

    # Verify all sentences stay within 3-12 words
    sent_bundle = json.loads((pack_dir / "sentences.json").read_text(encoding="utf-8"))
    for sent in sent_bundle["sentences"]:
        wc = count_english_words(sent["english"])
        assert 3 <= wc <= 12, f"Out-of-bounds word count ({wc}): {sent['english']}"

    # Verify compact total pack size (< 3.5 MB to keep APK under 40 MB)
    total_bytes = sum(p.stat().st_size for p in pack_dir.rglob("*.json"))
    assert total_bytes < 3_500_000, f"Bundled pack too large: {total_bytes / 1_048_576:.2f} MB"
