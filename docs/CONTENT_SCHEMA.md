# Fluento Content Pack Schema (`CONTENT_SCHEMA.md`)

All Fluento curriculum data is stored as versioned, JSON-Schema-validated, UTF-8 content packs under `assets/content/packs/<pack_id>/`. Packs are compiled offline at build time by [`tools/content_pipeline/`](../tools/content_pipeline/) and validated by `validate_packs.py` against Draft 2020-12 JSON Schemas.

---

## 1. Pack Directory Layout & Unit-Grouped Lesson Bundling

```text
assets/content/packs/core_en_ur_v1/
├── manifest.json          # Pack metadata, stats, file index, SHA-256 content_hash
├── units.json             # 6 CEFR units (A1-B2), 30 skills, multilingual guidebooks
├── vocab.json             # 1,200 curated English-Urdu (+hi/ar/ps/bn core) vocabulary items
├── sentences.json         # 2,500 deduplicated English-Urdu sentences (3-12 words)
├── roleplays.json         # 6 branching Tier-1 AI Tutor roleplay scenarios
└── lessons/
    ├── unit_1.json        # 30 lessons for Unit 1 (Skills u1_s1..u1_s5, 6 lessons each)
    ├── unit_2.json        # 30 lessons for Unit 2
    ├── unit_3.json        # 30 lessons for Unit 3
    ├── unit_4.json        # 30 lessons for Unit 4
    ├── unit_5.json        # 30 lessons for Unit 5
    └── unit_6.json        # 30 lessons for Unit 6
```

### Why Unit-Grouped Lesson Files (`lessons/unit_1.json`..`unit_6.json`)?
Instead of shipping 180 separate tiny JSON files, Fluento bundles all 30 lessons of each unit into a single compact `lessons/unit_<N>.json` file and lists every bundle explicitly in `manifest.json` under `lesson_files`. This design:
1. **Speeds up Flutter asset loading & SQLite seeding** (6 sequential asset reads instead of 180 platform channel round-trips).
2. **Keeps repository sync and PR diffs clean** (11 total JSON files per pack instead of 185).
3. **Preserves strict per-lesson validation**: `validate_packs.py` unwraps each bundle's `lessons` array and validates **every single lesson object** against [`schema_lesson.json`](../tools/content_pipeline/schema_lesson.json). (Standalone lesson JSON objects and raw arrays are also supported for custom packs.)

---

## 2. File Schemas

### 2.1 `manifest.json` (`schema_manifest.json`)

```json
{
  "schema_version": 1,
  "pack_id": "core_en_ur_v1",
  "version": "1.0.0",
  "title": { "en": "...", "ur": "...", "hi": "...", "ar": "...", "ps": "...", "bn": "..." },
  "description": { "en": "...", "ur": "..." },
  "source_languages": ["ur", "hi", "ar", "ps", "bn"],
  "target_language": "en",
  "cefr_range": "A1-B2",
  "generated_mode": "offline-seed",
  "license": "CC-BY-SA-4.0 / MIT (see ATTRIBUTIONS.md)",
  "content_hash": "<64-char lowercase SHA-256 hex>",
  "lesson_files": [
    "lessons/unit_1.json",
    "lessons/unit_2.json",
    "lessons/unit_3.json",
    "lessons/unit_4.json",
    "lessons/unit_5.json",
    "lessons/unit_6.json"
  ],
  "files": {
    "units": "units.json",
    "vocab": "vocab.json",
    "sentences": "sentences.json",
    "roleplays": "roleplays.json"
  },
  "stats": {
    "units": 6,
    "skills": 30,
    "lessons": 180,
    "exercises": 1260,
    "vocab_items": 1200,
    "sentences": 2500,
    "roleplays": 6
  }
}
```

- `content_hash`: Deterministic SHA-256 digest computed in canonical order over the exact UTF-8 bytes of `units.json`, `vocab.json`, `sentences.json`, `roleplays.json`, and each file in `lesson_files`. Used by the Flutter `ContentSeedService` for idempotent O(1) boot verification.

### 2.2 `units.json`

Top-level wrapper `{ "schema_version": 1, "units": [ ... ] }`. Each unit contains:
- `id` (`unit_1`..`unit_6`), `order_index` (`0..5`), `cefr` (`A1`..`B2`), `accent_hex`, `icon`
- `title`: 6-language map (`en`, `ur`, `hi`, `ar`, `ps`, `bn`)
- `subtitle`: 6-language map
- `guidebook`: 6-language markdown explaining the unit's core English grammar concepts contrasted with Urdu syntax
- `skills`: array of 5 skills per unit, each with `id` (`u1_s1`..`u6_s5`), `order_index`, `icon`, 6-language `title`, `objectives` (string list), and `tags`.

### 2.3 `lessons/unit_<N>.json` (`schema_lesson.json`)

Top-level wrapper:
```json
{
  "schema_version": 1,
  "unit_id": "unit_1",
  "lessons": [ { "...lesson..." } ]
}
```

Each lesson object conforms strictly to `schema_lesson.json`:
- `schema_version`: integer (`1`)
- `id`: unique lesson identifier (`u1_s1_l1`..`u6_s5_l6`)
- `unit_id`: parent unit (`unit_1`..`unit_6`)
- `skill_id`: parent skill (`u1_s1`..`u6_s5`)
- `order_index`: `0..5` within the skill
- `cefr`: `A1` | `A2` | `B1` | `B2`
- `estimated_minutes`: `1..30`
- `title`: 6-language map (`en`, `ur`, `hi`, `ar`, `ps`, `bn`)
- `objectives`: non-empty array of clear learning objectives
- `grammar_note`: 6-language markdown tip shown in the lesson's "Why?" / guidebook drawer
- `vocab_ids`: array of `v_XXXX` vocabulary IDs taught in this lesson
- `exercises`: ordered array of 6–8 exercise objects (7 per lesson in `core_en_ur_v1`)

### 2.4 `vocab.json` (`schema_vocab.json`)

Top-level wrapper `{ "schema_version": 1, "items": [ ... ] }`. Each item has:

| Field | Type | Constraints / Example |
| --- | --- | --- |
| `id` | `string` | Pattern `^v_[0-9]{4,}$` (e.g., `v_0001`..`v_1200`) |
| `word` | `string` | Unique canonical English headword (`"hello"`) |
| `pos` | `string` | `noun`, `verb`, `adjective`, `adverb`, `pronoun`, `preposition`, `conjunction`, `interjection`, `determiner`, `phrase` |
| `phonetic` | `string` | IPA transcription (`"/həˈloʊ/"`) |
| `translations` | `object` | Required `ur` (Nastaliq); optional `hi`, `ar`, `ps`, `bn` |
| `cefr` | `string` | `A1` \| `A2` \| `B1` \| `B2` |
| `frequency_rank` | `integer` | 1-based corpus rank (`1..1200`) |
| `unit_id` | `string` | `unit_1`..`unit_6` |
| `example_en` | `string` | Natural English example sentence |
| `example_ur` | `string` | Authentic Urdu Nastaliq translation |
| `emoji` | `string` | Unicode emoji (also mappable to OpenMoji/Twemoji hex codepoint) |

### 2.5 `sentences.json`

Top-level wrapper `{ "schema_version": 1, "sentences": [ ... ] }`. Every sentence has:
- `id` (`s_0001`..`s_2500`)
- `unit_id`, `skill_id`, `cefr`, `difficulty` (`1..4`)
- `english`: deduplicated English sentence strictly **3–12 words** long
- `translations`: `{ "ur": "..." }` (extensible to `hi`, `ar`, `ps`, `bn`)
- `audio_hint`: TTS speed hint (`"normal"` | `"slow"`)
- `tags`: string array

### 2.6 `roleplays.json`

Top-level wrapper `{ "schema_version": 1, "roleplays": [ ... ] }`. Contains 6 branching Tier-1 AI Tutor scenarios (`rp_cafe`, `rp_doctor`, `rp_airport`, `rp_job_interview`, `rp_shopping`, `rp_phone_call`). Each scenario includes:
- `id`, `unit_id`, `cefr`, `emoji`, 6-language `title`, bilingual `setting`, `bot_name`, bilingual `bot_role`
- `turns`: array of turn nodes (`id`, `bot_text_en`, `bot_text_ur`, `hint_ur`, `choices`)
- Each choice has `id`, `text_en`, `text_ur`, `quality` (`ideal` | `acceptable` | `needs_fix`), `feedback_en`, `feedback_ur`, and `next_turn_id` (`null` terminates the roleplay).

---

## 3. Exercise Envelope & All 12 Exercise Payload Schemas

Every exercise object shares this common envelope:

```json
{
  "id": "u1_s1_l1_e1",
  "type": "multiple_choice",
  "prompt": { "en": "...", "ur": "..." },
  "payload": { "...type-specific..." },
  "hints": [ { "en": "...", "ur": "..." } ],
  "explanation": { "en": "...", "ur": "..." },
  "difficulty": 1,
  "tags": ["greetings", "a1"]
}
```

### Exact Payload Schemas for the 12 Exercise Types

| # | `type` | Required `payload` Keys | Notes |
| --- | --- | --- | --- |
| 1 | `multiple_choice` | `mode` (`"text"`\|`"image"`), `question`, `options` (`[{id, text, emoji?, openmoji_hex?}]`), `correct_option_id` | Supports both text cards and emoji/vector picture cards. |
| 2 | `word_bank` | `source_text`, `source_lang`, `target_lang`, `correct_tokens`, `distractor_tokens`, `accepted_answers` | Tap or drag-reorder tiles into answer line. |
| 3 | `translate_to_en` | `source_text`, `source_lang`, `accepted_answers`, `word_bank_tokens`, `allow_typing` | Learner types English or toggles to word bank. |
| 4 | `translate_to_native` | `source_text`, `target_lang`, `accepted_answers`, `word_bank_tokens`, `is_rtl` | Full RTL Nastaliq Urdu word-bank tiles. |
| 5 | `listening` | `audio_text`, `normal_rate`, `slow_rate` (`0.65`), `accepted_answers`, `word_bank_tokens`, `translation_ur` | Offline `flutter_tts` normal + slow playback. |
| 6 | `speaking` | `target_text`, `phonetic`, `translation_ur`, `min_similarity` (`0.72`), `keywords`, `allow_skip_without_heart_loss` | Scored via normalized Levenshtein + token overlap; safe mic skip. |
| 7 | `match_pairs` | `pairs` (`[{id, left, right, emoji?}]`, min 3 pairs) | Tap-to-match English <-> Urdu/emoji pairs. |
| 8 | `fill_blank` | `sentence_template` (contains `___`), `blank_answer`, `options`, `accepted_answers`, `translation_ur`, `allow_typing` | Tap choice chip or type missing word. |
| 9 | `tap_hear` | `audio_text`, `slow_rate`, `options` (`[{id, text}]`, min 3), `correct_option_id`, `phonetic` | Audio-first word recognition with distractors. |
| 10 | `flashcard` | `vocab_id`, `word`, `pos`, `phonetic`, `translation_ur`, `emoji`, `example_en`, `example_ur` | 3D flip card; self-grade feeds SM-2 SRS scheduler directly. |
| 11 | `dialogue` | `context_en`, `context_ur`, `turns` (`[{speaker, text_en, text_ur}]`), `options` (`[{id, text_en, text_ur}]`), `correct_option_id` | Chat-bubble conversation completion. |
| 12 | `sentence_correction` | `incorrect_sentence`, `error_token`, `corrected_sentence`, `accepted_answers`, `options`, `grammar_rule_en`, `grammar_rule_ur` | Targets real Urdu -> English L1 interference mistakes. |

---

## 4. Schema Versioning & Migration Policy

1. Every manifest, unit bundle, vocab file, sentence file, roleplay file, and lesson carries an integer `schema_version` (currently `1`).
2. **Additive (minor) changes** (e.g., new optional metadata fields or additional source languages) increment `manifest.version` (`1.0.0 -> 1.1.0`) while keeping `schema_version: 1`.
3. **Breaking (major) changes** increment `schema_version` (`1 -> 2`). The Flutter `ContentSeedService` checks `schema_version` before ingesting a pack:
   - Supported versions (`<= kSupportedContentSchemaVersion`) run through a deterministic Dart migration adapter if `< current`.
   - Unsupported future versions (`> kSupportedContentSchemaVersion`) are rejected cleanly with a user-friendly "App update required for this pack" `AppFailure` — never crashing or corrupting existing Drift tables.
