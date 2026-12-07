# Fluento Architecture (`ARCHITECTURE.md`)

Fluento is a **100% offline-first**, privacy-preserving English learning application for Urdu speakers (plus Hindi, Arabic, Pashto, and Bengali) built with **Flutter 3.41 + Dart 3**, **Riverpod**, **GoRouter**, **Freezed**, and **Drift (SQLite)**.

---

## 1. Clean Architecture Layers

Fluento follows a strict **feature-first Clean Architecture** where dependencies point strictly inward toward pure Dart domain logic:

```mermaid
flowchart TB
    subgraph PRESENTATION["Presentation Layer (Flutter UI)"]
        SCREENS["Feature Screens\nOnboarding • Home Path • Lesson Player\nPractice Hub • Tutor • Stats • Profile"]
        WIDGETS["12 Exercise Widgets + BLUE Design System\nRTL-first • Bolt Mascot • 60fps Animations"]
    end

    subgraph STATE["State & Navigation Layer"]
        RIVERPOD["Riverpod Providers & AsyncNotifiers\n(riverpod_generator • Fully Mockable)"]
        ROUTER["GoRouter\nTyped Routes + Stateful Bottom-Nav Shell"]
    end

    subgraph DOMAIN["Pure Dart Domain Layer (ZERO Flutter Imports)"]
        RULES["Use Cases & Pure Calculators\nXP • Hearts • Streak/DST • SM-2 SRS\n10-Tier League Sim • Placement • Pronunciation • Mistake Diff"]
        ENTITIES["Immutable Entities & Result/Failure Sealed Types\n(freezed + json_serializable)"]
    end

    subgraph DATA["Data & Infrastructure Layer"]
        REPOS["Repositories & Idempotent Pack Seeder"]
        AUDIO["Offline Audio & Speech\nflutter_tts • audioplayers • speech_to_text"]
        TUTOR["AI Tutor (Graceful Degradation)\nTier 1 Offline -> Tier 2 BYOK -> Tier 3 Scaffold"]
        BACKUP["Backup/Export/Import (JSON + SQLite) • QR Transfer"]
    end

    subgraph STORAGE["Local Persistence (Zero Cloud / Zero Firebase)"]
        DRIFT[("Drift SQLite DB\n19 Indexed Tables + Versioned Migrations")]
        PREFS[("SharedPreferences (tiny flags)\nFlutterSecureStorage (optional BYOK key)")]
        PACKS[("Bundled Content Packs\nassets/content/packs/core_en_ur_v1/*.json")]
    end

    SCREENS --> RIVERPOD
    WIDGETS --> RIVERPOD
    SCREENS --> ROUTER
    RIVERPOD --> RULES
    RIVERPOD --> ENTITIES
    RIVERPOD --> REPOS
    REPOS --> DRIFT
    REPOS --> PACKS
    REPOS --> PREFS
    RIVERPOD --> AUDIO
    RIVERPOD --> TUTOR
    RIVERPOD --> BACKUP
    TUTOR --> PREFS
    BACKUP --> DRIFT
```

### Layer Boundary Rules
1. **Domain (`lib/features/*/domain/` & `lib/core/domain/`)**: **Zero `package:flutter/*` imports.** Contains immutable entities, sealed `Result<T>` / `AppFailure` types, repository contracts, and pure deterministic business logic (XP, hearts, streaks, SM-2 SRS, offline leagues, adaptive placement, pronunciation Levenshtein scoring, mistake diffing).
2. **Data (`lib/features/*/data/` & `lib/core/database/`)**: Implements repository contracts using Drift DAOs, local JSON pack loaders, `SharedPreferences` (tiny flags only), and `FlutterSecureStorage` (optional BYOK Gemini/Groq API key).
3. **Presentation (`lib/features/*/presentation/` & `lib/design_system/`)**: Renders BLUE Design System components, listens to Riverpod state, and enforces full RTL mirroring (`Directionality`, `EdgeInsetsDirectional`, bidi-safe text) and accessibility (`Semantics`, `>= 48dp` targets, up to `200%` font scaling).

---

## 2. Directory Layout

```text
lib/
├── core/
│   ├── audio/          # Offline TTS wrapper, SFX controller, speech_to_text scoring adapter
│   ├── config/         # Local feature_flags.json loader & typed flags
│   ├── database/       # Drift AppDatabase, 19 tables, DAOs, migrations, idempotent seeder
│   ├── errors/         # Sealed Result/AppFailure hierarchy + rolling local developer log
│   ├── notifications/  # flutter_local_notifications zonedSchedule daily streak reminders
│   ├── router/         # GoRouter shell routes & guards
│   └── utils/          # Clock abstraction (testable timestamps), RTL/bidi helpers
├── design_system/      # BLUE tokens, light/dark ThemeData, Bolt mascot, 15+ widgets, gallery
├── features/
│   ├── onboarding/     # Splash, language picker, carousel, goal setup, adaptive placement test
│   ├── home/           # Winding learning path, unit headers, grammar guidebook, jump-ahead test
│   ├── lesson/         # Lesson player, state persistence/restore, all 12 exercise widgets
│   ├── practice/       # SM-2 SRS Practice Hub, Mistakes Review, Listening/Speaking Drills, Words
│   ├── gamification/   # Hearts, streaks, gems, shop, quests, 10-tier leagues, 42 achievements
│   ├── tutor/          # Tier 1 offline diff + 6 roleplays, Tier 2 BYOK Gemini/Groq, Tier 3 stub
│   ├── translator/     # Local SQLite dictionary/phrasebook + optional ML Kit adapter hook
│   ├── stats/          # XP chart, accuracy, streak heatmap, SRS daily due forecast
│   └── profile/        # Multi-profile switcher, settings, JSON/SQLite backup, QR progress share
└── l10n/               # ARB translations (en, ur, hi, ar, ps, bn)
```

---

## 3. Drift (SQLite) Relational Schema Overview

All learner progress and seeded curriculum tables live in a single local SQLite database managed by **Drift** with foreign keys enabled (`PRAGMA foreign_keys = ON`), explicit indexes on hot query paths, and sequential schema migrations (`MigrationStrategy`).

| Group | Tables (19 Total) | Key Indexes & Notes |
| --- | --- | --- |
| **Profiles & Settings** | `profiles`, `settings` | Supports multiple local profiles on shared family devices (`profile_id` FK everywhere). |
| **Versioned Content** | `content_packs_installed`, `units`, `skills`, `lessons`, `exercises`, `vocab_items`, `sentences` | Idempotently seeded from `assets/content/packs/<pack_id>/`; re-seeds only when `content_hash` or `schema_version` changes. |
| **Learning Progress** | `lesson_progress`, `exercise_attempts`, `srs_cards` | Composite indexes on `(profile_id, lesson_id)` and `(profile_id, due_at)` for instant path rendering and SRS queues. |
| **Gamification** | `xp_events`, `streak_days`, `hearts_state`, `gems_wallet`, `quests`, `quest_progress`, `achievements_unlocked`, `league_state`, `league_rivals` | Append-only `xp_events` ledger; timestamp-based `hearts_state`; deterministic seed-based `league_rivals` bots. |

### Idempotent Seeding & Mid-Lesson Restore
- On cold boot, `ContentSeedService` compares `manifest.json`'s `content_hash` against `content_packs_installed`. If identical, startup skips seeding in `< 5 ms`.
- If a pack is new or upgraded, `units.json`, `vocab.json`, `sentences.json`, `roleplays.json`, and `lessons/unit_1.json..unit_6.json` are upserted inside a single SQLite transaction.
- Active lesson state (current exercise index, mistake re-queue list, combo count, elapsed milliseconds) is checkpointed locally after each answer so killing the app mid-lesson restores the exact screen and state on relaunch.

---

## 4. Riverpod Dependency Injection & Error Handling

- Every service, DAO, repository, and system clock (`ClockProvider`) is exposed via typed Riverpod providers.
- Unit and widget tests override `appDatabaseProvider` (using an in-memory `NativeDatabase.memory()`), `clockProvider`, and `audioServiceProvider` with zero platform channel flakiness.
- All fallible operations return `Result<T>` (`Success<T>` | `Failure<AppFailure>`). Unexpected exceptions are captured into a size-capped **local rolling log file** viewable and shareable from **Settings > Developer Logs** (API keys and secrets are scrubbed before logging).

---

## 5. Offline-First & Privacy Architecture

| Guarantee | Enforcement |
| --- | --- |
| **Zero Cloud / Zero Tracking** | No Firebase, no Google Services plugin, no analytics SDKs, no crash uploaders, no ad libraries. |
| **100% Airplane-Mode Playable** | Bundled variable fonts (`Nunito`, `Noto Nastaliq Urdu`), procedural CC0 WAV SFX, bundled JSON content pack, offline `flutter_tts`, offline SM-2 SRS, offline leagues, and Tier 1 AI Tutor. |
| **Strict Opt-In Network** | Only optional **AI Tutor Tier 2 (BYOK Gemini/Groq)** and optional **online dictionary cache** ever make outbound HTTPS calls — both clearly labeled with an in-app privacy notice and gated by feature flags in `assets/config/feature_flags.json`. |
| **Cleartext Blocked** | Android `network_security_config.xml` enforces HTTPS-only (`cleartextTrafficPermitted="false"`). |
| **Secret Isolation** | User-supplied BYOK API keys are stored exclusively in `flutter_secure_storage` (Android Keystore / iOS Keychain) and are never written to SQLite, SharedPreferences, backups, or logs. |
| **User Data Ownership** | Full JSON and SQLite backup/export/import + offline QR progress transfer + one-tap "Delete All Local Data" in Settings. |

---

## 6. Performance & APK Size Budgets

| Budget | Target | Engineering Strategy |
| --- | --- | --- |
| **Cold Start (mid-range Android)** | `< 2.0 s` | Hash-checked idempotent seeder; lazy-loaded unit lessons (`lessons/unit_1.json..unit_6.json`); zero blocking network calls on boot. |
| **Lesson Player Frame Rate** | `60 fps` | `const` widgets, custom lightweight `Bolt` & `FluentoConfetti` `CustomPainter`s, `RepaintBoundary` isolation, slivers for long word/lesson lists. |
| **Release APK Size (per ABI)** | `< 40 MB` | `--split-per-abi`, R8/ProGuard shrinking, variable TTF fonts (saves ~1.25 MB), compact minified pack JSON (~1.8–2.5 MB), procedural WAV SFX (<50 KB). |
| **Battery Impact** | Minimal | Timestamp-derived heart regeneration and league rival XP (zero background polling timers); `zonedSchedule` local reminders only. |
