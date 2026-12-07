# Fluento Content Pipeline (`tools/content_pipeline`)

The Fluento Content Pipeline is a deterministic, reproducible **Python 3** ETL and validation toolkit that builds versioned, offline-ready content packs under `assets/content/packs/<pack_id>/`.

> **Offline-first guarantee:** External APIs and open datasets are queried **only at build time** (when `--fetch-remote` is passed). The bundled Flutter app runs 100% offline with zero network calls.

---

## Quick Start

```bash
cd tools/content_pipeline
pip install -r requirements.txt

# 1. Build the deterministic v1 core pack (zero network required)
python build_pack.py --pack-id core_en_ur_v1 --offline-seed

# 2. (Optional) Enrich from live open APIs with polite rate limiting & graceful fallback
python build_pack.py --pack-id core_en_ur_v1 --fetch-remote

# 3. Validate all bundled packs against JSON Schemas + integrity checks
python validate_packs.py

# 4. Lint & run unit tests
ruff check .
pytest -v tests
```

---

## Data Sources & Licenses

All datasets and APIs used by the pipeline are free, open-licensed, and credited in [`ATTRIBUTIONS.md`](../../ATTRIBUTIONS.md) as well as the in-app **Licenses & Credits** screen:

| Source | What It Provides | License | Module Function |
| --- | --- | --- | --- |
| **Tatoeba** (`tatoeba.org`) | Parallel English <-> Urdu sentence pairs (filtered to 3–12 words, deduplicated) | CC BY 2.0 FR | `sources.fetch_tatoeba_pairs`, `sources.parse_tatoeba_tsv` |
| **Free Dictionary API** (`api.dictionaryapi.dev`) | Part of speech, IPA phonetics, definitions, example sentences | CC BY-SA 3.0 (Wiktionary) | `sources.fetch_dictionary_entry` |
| **Datamuse API** (`api.datamuse.com`) | Semantically similar words for distractor generation | Public corpora / WordNet | `sources.fetch_datamuse_distractors` |
| **Wiktionary / Kaikki** (`kaikki.org`) | Multilingual translations (`ur`, `hi`, `ar`, `ps`, `bn`), IPA, inflections | CC BY-SA 3.0 | `sources.parse_kaikki_jsonl` |
| **Public Word Frequency Lists** | CEFR A1–B2 difficulty banding and sentence complexity scoring | Public Domain / CC0 | `sources.frequency_to_cefr`, `sources.estimate_sentence_difficulty` |
| **OpenMoji / Twemoji** | Emoji codepoint mapping for picture-matching exercises | CC BY-SA 4.0 / CC BY 4.0 | `sources.emoji_to_openmoji_hex` |

---

## Build Modes: `--offline-seed` vs `--fetch-remote`

- **`--offline-seed` (default):**
  - Uses the curated, linguistically verified seed banks in `vocab_lexicon.py` and `curriculum_data.py`.
  - Requires **zero network access** and produces a **byte-for-byte deterministic** pack with a stable SHA-256 `content_hash`.
  - Used by CI (`.github/workflows/content-pipeline.yml`) and local reproducible builds.

- **`--fetch-remote`:**
  - Starts from the curated seed pack and enriches vocabulary entries and distractors using **Free Dictionary API**, **Datamuse**, and **Tatoeba** (or a local `--tatoeba-tsv` / `--kaikki-jsonl` dump).
  - Enforces polite rate limiting (`RateLimiter`) and degrades gracefully to offline seed data if an endpoint times out or returns non-200.

---

## Output Pack Structure

Running `build_pack.py --pack-id core_en_ur_v1` generates compact JSON files (~1.5–2.5 MB total so the Flutter APK stays well under 40 MB):

```text
assets/content/packs/core_en_ur_v1/
├── manifest.json          # Schema version, stats, file index, SHA-256 content_hash
├── units.json             # 6 units (A1 -> B2), 30 skills, multilingual guidebooks
├── vocab.json             # 1,200 curated English-Urdu (+hi/ar/ps/bn core) vocab items
├── sentences.json         # 2,500 deduplicated English-Urdu sentences (3-12 words)
├── roleplays.json         # 6 branching Tier-1 AI Tutor roleplay scenarios
└── lessons/
    ├── unit_1.json        # 30 lessons (Skills u1_s1..u1_s5, 6 lessons each)
    ├── unit_2.json        # 30 lessons
    ├── unit_3.json        # 30 lessons
    ├── unit_4.json        # 30 lessons
    ├── unit_5.json        # 30 lessons
    └── unit_6.json        # 30 lessons
```

Every pack file is validated by `validate_packs.py` against:
- [`schema_manifest.json`](schema_manifest.json)
- [`schema_lesson.json`](schema_lesson.json) (including strict per-type payload rules for all 12 exercise types)
- [`schema_vocab.json`](schema_vocab.json)

---

## Adding a New Language or Content Pack

### Adding a New Source Language
1. Add the ISO-639-1 code to `schema_manifest.json` (`source_languages` enum) and `schema_lesson.json` (`fullMultilangText` / `coreMultilangText`).
2. Add the language key to unit/skill titles, grammar guidebooks, and `MULTILANG_CORE` in `vocab_lexicon.py` and `curriculum_data.py`.
3. Add the language mapping to `KAIKKI_LANG_MAP` in `sources.py` if ingesting Kaikki JSONL dumps.
4. Run `python build_pack.py --pack-id core_en_ur_v1 --offline-seed` and `python validate_packs.py`.

### Creating a New Pack (e.g., `business_en_ur_v1`)
1. Define your curriculum units/skills/vocab module or pass `--pack-id business_en_ur_v1` to `build_pack.py`.
2. Register the new pack folder in `pubspec.yaml` under `flutter.assets` (or load it dynamically as a downloadable pack in v1.1).
3. Run `python validate_packs.py` and `pytest -v tests` to verify full schema compliance and deterministic hashes.
