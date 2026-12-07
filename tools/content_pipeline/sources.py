"""Data source fetchers, parsers, and frequency mappers for the Fluento pipeline.

All external network calls are strictly build-time only (enabled via
``--fetch-remote``) and degrade gracefully to ``None`` / empty collections
when offline or rate-limited. Runtime Flutter builds never call these APIs.

Supported open-licensed sources:
- Tatoeba (CC BY 2.0 FR): English <-> Urdu parallel sentences
- Free Dictionary API (dictionaryapi.dev, Wiktionary CC BY-SA 3.0): POS, IPA, examples
- Datamuse API (WordNet / public corpora): semantically related distractors
- Wiktionary / Kaikki JSONL (CC BY-SA 3.0): multilingual translations & inflections
- Public word-frequency lists: CEFR A1-B2 banding and difficulty scoring
- OpenMoji / Twemoji (CC BY-SA 4.0 / CC BY 4.0): codepoint mapping for picture cards
"""

from __future__ import annotations

import json
import re
import time
from collections.abc import Iterable
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

import requests

FREE_DICTIONARY_URL = "https://api.dictionaryapi.dev/api/v2/entries/en/{word}"
DATAMUSE_URL = "https://api.datamuse.com/words"
TATOEBA_API_URL = "https://tatoeba.org/en/api_v0/search"
USER_AGENT = "FluentoContentPipeline/1.0 (+https://github.com/taezeem14/fluento-english-app)"

_WORD_RE = re.compile(r"[A-Za-z]+(?:'[A-Za-z]+)?")
_CLEAN_SINGLE_WORD_RE = re.compile(r"^[a-z]{2,18}$")

# ISO-639-1 codes mapped to Kaikki language keys/names
KAIKKI_LANG_MAP: dict[str, str] = {
    "ur": "ur",
    "urdu": "ur",
    "hi": "hi",
    "hindi": "hi",
    "ar": "ar",
    "arabic": "ar",
    "ps": "ps",
    "pashto": "ps",
    "bn": "bn",
    "bengali": "bn",
}


@dataclass(slots=True)
class RateLimiter:
    """Polite fixed-interval rate limiter for public community APIs."""

    min_interval_seconds: float = 0.25
    _last_call: float = field(default=0.0, init=False, repr=False)

    def wait(self) -> None:
        """Sleep only as long as needed to respect ``min_interval_seconds``."""
        now = time.monotonic()
        elapsed = now - self._last_call
        if self._last_call > 0.0 and elapsed < self.min_interval_seconds:
            time.sleep(self.min_interval_seconds - elapsed)
        self._last_call = time.monotonic()


@dataclass(frozen=True, slots=True)
class DictionaryEntry:
    """Normalized entry from Free Dictionary API."""

    word: str
    phonetic: str
    pos: str
    definition: str
    example: str | None = None


@dataclass(frozen=True, slots=True)
class KaikkiWordRecord:
    """Normalized word metadata extracted from a Wiktionary/Kaikki JSONL dump."""

    word: str
    pos: str
    phonetic: str
    translations: dict[str, str]
    inflections: tuple[str, ...]


def normalize_text(text: str) -> str:
    """Normalize English text for deduplication checks."""
    cleaned = re.sub(r"\s+", " ", text.strip())
    return cleaned.casefold()


def count_english_words(sentence: str) -> int:
    """Count alphabetic word tokens in an English sentence."""
    return len(_WORD_RE.findall(sentence))


def frequency_to_cefr(rank: int) -> str:
    """Map a 1-based word frequency rank to a CEFR band (A1-B2).

    Bands are calibrated for Fluento's 1,200-word core v1 lexicon and general
    public frequency lists:
    - 1..400   -> A1 (Beginner / everyday survival)
    - 401..800 -> A2 (Elementary / travel, work, plans)
    - 801..1050 -> B1 (Intermediate / health, tech, real conversations)
    - 1051+    -> B2 (Upper-intermediate / opinions, interviews, nuance)
    """
    if rank <= 400:
        return "A1"
    if rank <= 800:
        return "A2"
    if rank <= 1050:
        return "B1"
    return "B2"


def cefr_to_difficulty(cefr: str) -> int:
    """Map CEFR level string to integer exercise/sentence difficulty (1..4)."""
    mapping = {"A1": 1, "A2": 2, "B1": 3, "B2": 4}
    return mapping.get(cefr.upper(), 1)


def estimate_sentence_difficulty(
    sentence: str,
    freq_map: dict[str, int] | None = None,
) -> tuple[str, int]:
    """Estimate CEFR band and difficulty (1..4) from word frequency + length."""
    tokens = [t.lower() for t in _WORD_RE.findall(sentence)]
    if not tokens:
        return ("A1", 1)

    if freq_map:
        ranks = [freq_map.get(tok, 1100) for tok in tokens]
        top_rank = sorted(ranks)[int(len(ranks) * 0.75)]
    else:
        avg_len = sum(len(t) for t in tokens) / len(tokens)
        top_rank = int(avg_len * 180 + len(tokens) * 35)

    if len(tokens) <= 5 and top_rank <= 420:
        return ("A1", 1)
    if len(tokens) <= 8 and top_rank <= 820:
        return ("A2", 2)
    if top_rank <= 1080:
        return ("B1", 3)
    return ("B2", 4)


def emoji_to_openmoji_hex(emoji: str) -> str:
    """Convert a Unicode emoji string to its OpenMoji/Twemoji hex codepoint ID."""
    parts = [f"{ord(ch):X}" for ch in emoji if ord(ch) != 0xFE0F]
    return "-".join(parts)


def deduplicate_sentences(
    rows: Iterable[dict[str, Any]],
    *,
    min_words: int = 3,
    max_words: int = 12,
) -> list[dict[str, Any]]:
    """Filter sentences to [min_words, max_words] and deduplicate by English text."""
    seen: set[str] = set()
    result: list[dict[str, Any]] = []
    for row in rows:
        en = str(row.get("english", "")).strip()
        ur = str(row.get("translations", {}).get("ur", "")).strip()
        if not en or not ur:
            continue
        wc = count_english_words(en)
        if wc < min_words or wc > max_words:
            continue
        key = normalize_text(en)
        if key in seen:
            continue
        seen.add(key)
        result.append(row)
    return result


def _make_session() -> requests.Session:
    session = requests.Session()
    session.headers.update({"User-Agent": USER_AGENT, "Accept": "application/json"})
    return session


def fetch_dictionary_entry(
    word: str,
    *,
    session: requests.Session | None = None,
    limiter: RateLimiter | None = None,
    timeout: float = 6.0,
) -> DictionaryEntry | None:
    """Fetch phonetic, POS, definition, and example from Free Dictionary API.

    Returns ``None`` gracefully on HTTP errors, missing words, or network issues.
    """
    clean_word = word.strip().lower()
    if not clean_word:
        return None
    sess = session or _make_session()
    if limiter is not None:
        limiter.wait()
    try:
        resp = sess.get(FREE_DICTIONARY_URL.format(word=clean_word), timeout=timeout)
        if resp.status_code != 200:
            return None
        payload = resp.json()
        if not isinstance(payload, list) or not payload:
            return None
        entry = payload[0]
        phonetic = str(entry.get("phonetic") or "").strip()
        if not phonetic:
            for ph in entry.get("phonetics", []):
                text = str(ph.get("text") or "").strip()
                if text:
                    phonetic = text
                    break
        meanings = entry.get("meanings") or []
        pos = "noun"
        definition = ""
        example: str | None = None
        if meanings:
            first_meaning = meanings[0]
            pos = str(first_meaning.get("partOfSpeech") or "noun").lower()
            defs = first_meaning.get("definitions") or []
            if defs:
                definition = str(defs[0].get("definition") or "").strip()
                raw_example = defs[0].get("example")
                if raw_example:
                    example = str(raw_example).strip()
        return DictionaryEntry(
            word=clean_word,
            phonetic=phonetic or f"/{clean_word}/",
            pos=pos,
            definition=definition,
            example=example,
        )
    except (requests.RequestException, ValueError, KeyError, IndexError):
        return None


def fetch_datamuse_distractors(
    word: str,
    *,
    max_results: int = 6,
    session: requests.Session | None = None,
    limiter: RateLimiter | None = None,
    timeout: float = 6.0,
) -> list[str]:
    """Fetch semantically similar distractor words from Datamuse API.

    Gracefully returns an empty list if offline or request fails.
    """
    clean_word = word.strip().lower()
    if not clean_word:
        return []
    sess = session or _make_session()
    if limiter is not None:
        limiter.wait()
    try:
        resp = sess.get(
            DATAMUSE_URL,
            params={"ml": clean_word, "max": max(max_results * 2, 10)},
            timeout=timeout,
        )
        if resp.status_code != 200:
            return []
        items = resp.json()
        if not isinstance(items, list):
            return []
        distractors: list[str] = []
        for item in items:
            candidate = str(item.get("word") or "").strip().lower()
            if (
                candidate != clean_word
                and _CLEAN_SINGLE_WORD_RE.match(candidate)
                and candidate not in distractors
            ):
                distractors.append(candidate)
            if len(distractors) >= max_results:
                break
        return distractors
    except (requests.RequestException, ValueError, KeyError):
        return []


def parse_tatoeba_tsv(
    tsv_lines: Iterable[str],
    *,
    min_words: int = 3,
    max_words: int = 12,
    freq_map: dict[str, int] | None = None,
) -> list[dict[str, Any]]:
    """Parse Tatoeba tab-separated English-Urdu sentence pairs.

    Supports both 2-column (``en\\tur``) and 4-column
    (``en_id\\ten\\tur_id\\tur``) Tatoeba export formats.
    """
    raw_rows: list[dict[str, Any]] = []
    for line in tsv_lines:
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        parts = stripped.split("\t")
        if len(parts) >= 4:
            en, ur = parts[1].strip(), parts[3].strip()
        elif len(parts) >= 2:
            en, ur = parts[0].strip(), parts[1].strip()
        else:
            continue
        cefr, diff = estimate_sentence_difficulty(en, freq_map)
        raw_rows.append(
            {
                "english": en,
                "translations": {"ur": ur},
                "cefr": cefr,
                "difficulty": diff,
                "source": "tatoeba",
            }
        )
    return deduplicate_sentences(raw_rows, min_words=min_words, max_words=max_words)


def fetch_tatoeba_pairs(
    *,
    tsv_path: Path | None = None,
    query: str = "",
    limit: int = 100,
    min_words: int = 3,
    max_words: int = 12,
    freq_map: dict[str, int] | None = None,
    session: requests.Session | None = None,
    limiter: RateLimiter | None = None,
    timeout: float = 8.0,
) -> list[dict[str, Any]]:
    """Load English-Urdu sentence pairs from a local Tatoeba TSV dump or API.

    Prefers ``tsv_path`` when provided; otherwise queries Tatoeba's public
    search API with polite rate limiting and graceful offline fallback.
    """
    if tsv_path is not None and tsv_path.exists():
        with tsv_path.open("r", encoding="utf-8") as fh:
            return parse_tatoeba_tsv(
                fh,
                min_words=min_words,
                max_words=max_words,
                freq_map=freq_map,
            )[:limit]

    sess = session or _make_session()
    if limiter is not None:
        limiter.wait()
    try:
        resp = sess.get(
            TATOEBA_API_URL,
            params={"from": "eng", "to": "urd", "query": query, "sort": "relevance"},
            timeout=timeout,
        )
        if resp.status_code != 200:
            return []
        data = resp.json()
        results = data.get("results") or []
        raw_rows: list[dict[str, Any]] = []
        for item in results:
            en = str(item.get("text") or "").strip()
            translations = item.get("translations") or []
            ur = ""
            for group in translations:
                if isinstance(group, list):
                    for tr in group:
                        if tr.get("lang") == "urd" and tr.get("text"):
                            ur = str(tr["text"]).strip()
                            break
                if ur:
                    break
            if en and ur:
                cefr, diff = estimate_sentence_difficulty(en, freq_map)
                raw_rows.append(
                    {
                        "english": en,
                        "translations": {"ur": ur},
                        "cefr": cefr,
                        "difficulty": diff,
                        "source": "tatoeba",
                    }
                )
        return deduplicate_sentences(
            raw_rows,
            min_words=min_words,
            max_words=max_words,
        )[:limit]
    except (requests.RequestException, ValueError, KeyError):
        return []


def parse_kaikki_jsonl(
    lines: Iterable[str],
    *,
    target_langs: tuple[str, ...] = ("ur", "hi", "ar", "ps", "bn"),
) -> dict[str, KaikkiWordRecord]:
    """Parse Wiktionary/Kaikki JSONL entries into normalized word records.

    Extracts part of speech, IPA pronunciation, inflected forms, and native
    language translations for English headwords.
    """
    allowed = set(target_langs)
    records: dict[str, KaikkiWordRecord] = {}
    for line in lines:
        stripped = line.strip()
        if not stripped:
            continue
        try:
            obj = json.loads(stripped)
        except json.JSONDecodeError:
            continue
        if obj.get("lang_code") not in (None, "en"):
            continue
        word = str(obj.get("word") or "").strip().lower()
        if not word:
            continue
        pos = str(obj.get("pos") or "noun").lower()
        phonetic = ""
        for sound in obj.get("sounds") or []:
            ipa = str(sound.get("ipa") or "").strip()
            if ipa:
                phonetic = ipa
                break
        translations: dict[str, str] = {}
        for tr in obj.get("translations") or []:
            raw_code = str(tr.get("code") or tr.get("lang") or "").strip().lower()
            mapped = KAIKKI_LANG_MAP.get(raw_code)
            tr_word = str(tr.get("word") or "").strip()
            if mapped in allowed and tr_word and mapped not in translations:
                translations[mapped] = tr_word
        inflections_list: list[str] = []
        for form in obj.get("forms") or []:
            form_text = str(form.get("form") or "").strip()
            if form_text and form_text != word and form_text not in inflections_list:
                inflections_list.append(form_text)
        records[word] = KaikkiWordRecord(
            word=word,
            pos=pos,
            phonetic=phonetic or f"/{word}/",
            translations=translations,
            inflections=tuple(inflections_list[:6]),
        )
    return records
