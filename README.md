<div align="center">

<!-- Mascot / Banner Placeholder: drop real artwork in docs/screenshots/hero_banner.png -->
<img src="docs/screenshots/hero_banner.png" alt="Fluento — Bolt the Blue Mascot" width="220" />

# FLUENTO

### Learn English from Urdu — 100% Offline, Zero Tracking, Actually Fun.

*No Wi-Fi? No problem. No creepy green owl guilt-tripping your inbox? Even better. Meet **Bolt**.*

[![CI](https://github.com/taezeem14/fluento-english-app/actions/workflows/ci.yml/badge.svg)](https://github.com/taezeem14/fluento-english-app/actions/workflows/ci.yml)
[![Latest Release](https://img.shields.io/github/v/release/taezeem14/fluento-english-app?include_prereleases&color=1CB0F6)](https://github.com/taezeem14/fluento-english-app/releases)
[![Downloads](https://img.shields.io/github/downloads/taezeem14/fluento-english-app/total?color=58CC02)](https://github.com/taezeem14/fluento-english-app/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-1CB0F6.svg)](LICENSE)
[![Flutter](https://img.shields.io/badge/Flutter-3.41.3-02569B?logo=flutter&logoColor=white)](.flutter-version)
[![Dart](https://img.shields.io/badge/Dart-3.11-0175C2?logo=dart&logoColor=white)](pubspec.yaml)
[![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20iOS%20%7C%20Web-58CC02)](#download-the-apk)
[![Offline First](https://img.shields.io/badge/Offline-100%25%20Local--First-1899D6)](#what-is-this)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-FFC800.svg)](CONTRIBUTING.md)
[![Stars](https://img.shields.io/github/stars/taezeem14/fluento-english-app?style=social)](https://github.com/taezeem14/fluento-english-app/stargazers)

</div>

---

## What is this?

**Fluento** is a free, open-source, Duolingo-style English learning app built specifically for **Urdu speakers** (plus **Hindi, Arabic, Pashto, and Bengali**) going from CEFR **A1 to B2**.

Why does it exist?
- **Data is expensive & spotty.** Most language apps freeze the second your 4G drops. Fluento runs **100% offline in airplane mode** — lessons, Nastaliq Urdu typography, TTS audio, spaced repetition, leagues, achievements, stats, and even a rule-based AI Tutor all live right on your phone.
- **Privacy isn't optional.** Zero Firebase. Zero ads. Zero telemetry. Zero account walls. Your progress stays in a local SQLite database on your device, and you can export or nuke it whenever you want.
- **Proper RTL & Nastaliq respect.** Every screen mirrors cleanly in RTL (`Directionality`, `EdgeInsetsDirectional`, bidi-safe mixed English + Urdu sentences, generous Noto Nastaliq Urdu line-height so no *nuqta* ever gets clipped).

---

## Screenshots & GIF Gallery

> **Maintainer note:** Drop real screenshots and screen-recordings into [`docs/screenshots/`](docs/screenshots/) using the filenames below and they will light up automatically.

| Onboarding & RTL | Home Learning Path | Lesson Player | AI Tutor & Stats |
| :---: | :---: | :---: | :---: |
| ![Onboarding](docs/screenshots/onboarding_ur.png) | ![Learning Path](docs/screenshots/home_path.png) | ![Lesson Player](docs/screenshots/lesson_player.png) | ![Stats & Tutor](docs/screenshots/stats_tutor.png) |
| *Full Nastaliq Urdu RTL* | *Winding path + crowns* | *12 interactive exercises* | *Offline tutor + heatmaps* |

---

## Features

### Learning & Curriculum
- Adaptive ~15-question **CEFR Placement Test** (A1–B2) + Unit **Jump-Ahead** tests.
- Winding **Learning Path** with unit headers, **Grammar Guidebooks** in Urdu/native languages, and skill mastery crowns with review decay.
- **12 distinct exercise types**: Multiple Choice (text & image), Word Bank (tap + drag reorder), Native -> English, English -> Native (Urdu RTL word bank), Listening (normal & slow), Speaking (word-level diff highlighting, mic-safe skip), Match Pairs, Fill in the Blank, Tap What You Hear, Flashcard Review, Dialogue Completion, and Sentence Correction.
- **Mid-lesson crash/kill restore** — force-close mid-lesson and pick up right where you left off.

### Gamification (Pure Offline Engine)
- **XP & Level Curve** with combo, perfect-lesson, daily-first, and capped speed bonuses.
- **Hearts** (max 5, 1 regens every 4h from timestamps, or refill via Practice / Gems).
- **Streaks** with local timezone/DST awareness, backwards-clock-tampering guard, **Streak Freezes**, and **Weekend Amulet**.
- **Gems & Shop** — buy freezes, heart refills, themes, and outfits for **Bolt** (Scholar, Astronaut, Cricket, Royal).
- **Daily Quests** (3/day randomized) + **Monthly Challenge**.
- **10-Tier Offline Leagues** (Bronze -> Diamond) against 29 deterministic bot rivals whose XP ticks up realistically with the clock.
- **40+ Achievements** with unlock badges.

### Practice & Spaced Repetition (SM-2)
- Full **SM-2 SRS scheduler**: mistakes auto-create or demote cards; reviews push intervals out.
- **Practice Hub**: Smart Due Review, Mistakes Review, Listening Drills, Speaking Drills.
- **Words Collection**: every learned word with strength meter, search/filter, tap-to-hear, definitions, and examples.

### Speaking, Listening & Dictionary
- Offline **TTS** (`flutter_tts`) with normal & 0.65x slow mode + selectable speed.
- On-device **Speech Recognition** (`speech_to_text`) scored by normalized Levenshtein + token overlap.
- **Offline Translator** & **Local SQLite Dictionary** (+ optional cached online lookup).

### AI Tutor (3 Tiers, Graceful Degradation)
- **Tier 1 (Default — 100% Offline)**: Rule-based mistake diff engine (missing/extra/misordered words, articles, tenses), unit grammar notes, and **6 branching roleplay scenarios** (Cafe, Doctor, Airport, Job Interview, Shopping, Phone Call).
- **Tier 2 (Optional BYOK)**: Paste your own **Gemini** or **Groq** API key (stored exclusively in `flutter_secure_storage`, never logged) for free-form English + Urdu coaching with rate limiting, retries, and auto-fallback to Tier 1.
- **Tier 3 (Feature-Flagged Scaffold)**: Clean interface ready for on-device small LLMs in v1.1.

### Offline, Privacy & Accessibility
- **Multi-profile switcher** on one phone (great for shared family devices).
- **Backup / Export / Import** (JSON & SQLite file) + **Progress Share Card** + **QR Progress Transfer**.
- **Accessibility**: Semantics labels, >=48dp tap targets, WCAG AA contrast, 200% font scaling, and reduce-motion support.

---

## Download the APK

Grab the latest release straight from GitHub Releases — no Play Store required:

1. Head to the **[Releases page](https://github.com/taezeem14/fluento-english-app/releases)**.
2. Pick the right APK for your Android phone:
   - **`Fluento-vX.Y.Z-arm64-v8a.apk`** *(Recommended)* — smallest download, works on ~95% of Android phones made since 2017.
   - **`Fluento-vX.Y.Z-armeabi-v7a.apk`** — older 32-bit Android phones.
   - **`Fluento-vX.Y.Z-universal.apk`** — not sure which CPU you have? This works on every Android phone.
3. *(Optional, big-brain security move)* Verify the checksum against `SHA256SUMS.txt`:
   ```bash
   sha256sum -c SHA256SUMS.txt --ignore-missing
   ```
4. On your phone, allow **Install unknown apps** for your browser/file manager, tap the APK, and hit **Install**.

> **Want bleeding-edge builds?** Every push to `main` publishes a rolling **[Nightly pre-release](https://github.com/taezeem14/fluento-english-app/releases/tag/nightly)** (`Fluento-nightly-universal.apk`).

---

## Tech Stack

| Layer | Choice | Why |
| --- | --- | --- |
| UI & Cross-Platform | **Flutter 3.41 + Dart 3** | 60fps on mid-range Android, Android-first with iOS & Web compiling |
| State & DI | **Riverpod + `riverpod_generator`** | Compile-safe DI, reactive streams, trivial test overrides |
| Navigation | **GoRouter** | Typed routes + stateful bottom-nav shell routes |
| Models | **Freezed + `json_serializable`** | Immutable domain entities & union types |
| Database | **Drift (SQLite)** | Indexed relational tables, schema migrations, reactive streams |
| Secrets | **`flutter_secure_storage`** | Hardware-backed Keystore/Keychain for optional BYOK API keys |
| Audio & Speech | **`flutter_tts`, `audioplayers`, `speech_to_text`** | 100% offline TTS, crisp original SFX, on-device mic scoring |
| Charts & QR | **`fl_chart`, `qr_flutter`, `mobile_scanner`** | Native XP/SRS charts & offline QR progress sharing |
| Fonts | **Bundled Nunito + Noto Nastaliq Urdu** | Zero network needed for crisp Nastaliq RTL + rounded Latin |
| Content Pipeline | **Python 3 (`ruff`, `pytest`, `jsonschema`)** | Reproducible offline pack builder from open CC/OFL sources |

---

## Architecture

```mermaid
flowchart TB
    UI["Presentation Layer\nScreens • 12 Exercise Widgets • BLUE Design System"]
    STATE["State Layer\nRiverpod Notifiers & Controllers • GoRouter"]
    DOMAIN["Pure Dart Domain Layer (Zero Flutter Imports)\nXP • Hearts • Streak • SM-2 SRS • Leagues • Placement • Pronunciation • Mistake Diff"]
    DATA["Data Layer\nRepositories • Seed Service • Backup/QR • Audio/TTS • AI Tutor Tiers 1-3"]
    DB[("Drift SQLite DB\n19 Indexed Tables + Migrations")]
    PACKS[("Bundled Content Packs\nassets/content/packs/*.json")]

    UI --> STATE
    STATE --> DOMAIN
    STATE --> DATA
    DATA --> DB
    DATA --> PACKS
```

```text
lib/
├── core/               # database (Drift), audio, notifications, errors, logging, router, config
├── design_system/      # BLUE tokens, light/dark themes, Bolt mascot, 15+ components, gallery
├── features/
│   ├── onboarding/     # splash, language select, carousel, goal, adaptive placement test
│   ├── home/           # winding learning path, unit headers, guidebook, jump-ahead test
│   ├── lesson/         # lesson player, controller, state restore, all 12 exercise widgets
│   ├── practice/       # SM-2 SRS hub, mistakes, drills, words collection & word detail
│   ├── gamification/   # XP, hearts, streaks, gems, shop, quests, 10-tier leagues, 40+ achievements
│   ├── tutor/          # Tier 1 offline diff + 6 roleplays, Tier 2 BYOK Gemini/Groq, Tier 3 scaffold
│   ├── translator/     # offline translator + local/cached dictionary
│   ├── stats/          # XP chart, streak heatmap, SRS due forecast
│   └── profile/        # multi-profile switcher, settings, backup/import, QR share, dev logs
└── l10n/               # ARB localizations (en, ur, hi, ar, ps, bn)
tools/content_pipeline/ # Python ETL, JSON Schema validation & pytest suite
docs/                   # ARCHITECTURE, CONTENT_SCHEMA, GAME_RULES, DECISIONS, STATUS
```

---

## How the Game Rules Work

Full mathematical specs live in [`docs/GAME_RULES.md`](docs/GAME_RULES.md). TL;DR:

| Mechanic | Rule |
| --- | --- |
| **Lesson XP** | `10` base + `2` per correct exercise + combo bonus + `+10` perfect bonus + `+15` daily first lesson + capped speed bonus |
| **Hearts** | Max `5`; `-1` on wrong answer; regenerates `1` every `4 hours` (computed from timestamps, no background battery drain); refill via Practice or Gems |
| **Streak** | Extends when daily XP goal OR >=1 lesson is completed in local timezone; detects & ignores backwards clock jumps; supports max `2` Streak Freezes |
| **Leagues** | 10 tiers (Bronze -> Diamond), 30-player group (`1` learner + `29` deterministic bots); top 10 promote, bottom 5 demote weekly |
| **Daily Quests** | 3 randomized daily quests + monthly badge challenge rewarding Gems |
| **SM-2 SRS** | Wrong answers create/reset cards (`interval = 1d`, `ease >= 1.3`); correct reviews expand interval by ease factor |

---

## Content Pipeline

Lessons, vocabulary, and example sentences are built offline at build time using [`tools/content_pipeline/`](tools/content_pipeline/) from open-licensed datasets (**Tatoeba**, **Free Dictionary API**, **Datamuse**, **Wiktionary/Kaikki**, public word-frequency lists, and **OpenMoji/Twemoji** — full credits in [`ATTRIBUTIONS.md`](ATTRIBUTIONS.md)).

```bash
cd tools/content_pipeline
pip install -r requirements.txt
python build_pack.py --pack-id core_en_ur_v1 --offline-seed
python validate_packs.py
pytest -v
```

Want to add a new language or pack? Check [`docs/CONTENT_SCHEMA.md`](docs/CONTENT_SCHEMA.md) and open a PR!

---

## Run It Locally

### Prerequisites
- Flutter matching [`.flutter-version`](.flutter-version) (`3.41.3`)
- Java 17 (for Android builds)
- Python 3.11+ (only if running the content pipeline)

### Setup & Run (Windows / Linux / macOS)

```bash
git clone https://github.com/taezeem14/fluento-english-app.git
cd fluento-english-app

flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter gen-l10n

# Run on Android / Web
flutter run
```

### Test & Build

```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze --fatal-infos
flutter test --coverage

# Build split-per-ABI Android release APKs
flutter build apk --release --split-per-abi
```

### Troubleshooting FAQ
- **Generated files missing (`*.g.dart` / `*.freezed.dart`)?** Run `dart run build_runner build --delete-conflicting-outputs`.
- **Android build complains about `key.properties`?** It automatically falls back to debug signing when `android/key.properties` is absent!
- **Urdu text looks clipped?** Make sure bundled `NotoNastaliqUrdu-Variable.ttf` is present in `assets/fonts/` and never override line-height below `1.9` on Nastaliq text.

---

## CI/CD Explained

```mermaid
flowchart LR
    PR["Push / Pull Request"] --> CI["ci.yml\nFlutter Analyze & Test\nPython Ruff & Pytest\nJSON Schema Validator"]
    MAIN["Merge to main"] --> NIGHTLY["nightly.yml\nUniversal APK\nRolling Nightly Pre-release"]
    TAG["git tag v1.0.0\npush --tags"] --> REL["build-apk.yml\nTests Gate -> Split APKs + Universal + AAB\nSHA256SUMS + Auto Release Notes"]
    MANUAL["Manual Dispatch"] --> PIPE["content-pipeline.yml\nRegenerate Packs -> Auto PR"]
```

### Cutting a Release
```bash
git tag v1.0.0
git push origin v1.0.0
```

### Setting Up Release Signing Secrets
Generate your upload keystore once (never commit it!):
```bash
keytool -genkey -v -keystore fluento-release.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias fluento
```
Base64-encode it:
- **Linux/macOS:** `base64 -w 0 fluento-release.jks` (or `base64 -i fluento-release.jks | tr -d '\n'`)
- **Windows PowerShell:** `[Convert]::ToBase64String([IO.File]::ReadAllBytes("fluento-release.jks")) | Set-Clipboard`

Add these 4 repository secrets under **GitHub > Settings > Secrets and variables > Actions**:
1. `ANDROID_KEYSTORE_BASE64`
2. `ANDROID_KEYSTORE_PASSWORD`
3. `ANDROID_KEY_ALIAS`
4. `ANDROID_KEY_PASSWORD`

---

## Roadmap & Community

- **Roadmap Issues:** [Phase 0 (#1)](https://github.com/taezeem14/fluento-english-app/issues/1) · [Phase 1 (#2)](https://github.com/taezeem14/fluento-english-app/issues/2) · [Phase 2 (#3)](https://github.com/taezeem14/fluento-english-app/issues/3) · [Phase 3 (#4)](https://github.com/taezeem14/fluento-english-app/issues/4) · [Phase 4 (#5)](https://github.com/taezeem14/fluento-english-app/issues/5) · [Phase 5 (#6)](https://github.com/taezeem14/fluento-english-app/issues/6) · [Phase 6 (#7)](https://github.com/taezeem14/fluento-english-app/issues/7) · [Phase 7 (#8)](https://github.com/taezeem14/fluento-english-app/issues/8) · [Phase 8 (#9)](https://github.com/taezeem14/fluento-english-app/issues/9) · [v1.1 Ideas (#10)](https://github.com/taezeem14/fluento-english-app/issues/10)
- **Docs Index:** [`docs/README.md`](docs/README.md)
- **Contributing:** [`CONTRIBUTING.md`](CONTRIBUTING.md)
- **Code of Conduct:** [`CODE_OF_CONDUCT.md`](CODE_OF_CONDUCT.md)
- **Security Policy:** [`SECURITY.md`](SECURITY.md)
- **Attributions & Credits:** [`ATTRIBUTIONS.md`](ATTRIBUTIONS.md)
- **License:** [MIT](LICENSE)

---

<div align="center">

Built with blue pixels, Nastaliq love, and zero tracking.

**If Fluento helps you or someone you know learn English offline, drop a star on the repo — it literally keeps Bolt's arc-reactor glowing!**

</div>
