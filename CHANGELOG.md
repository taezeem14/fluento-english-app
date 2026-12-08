# Changelog

All notable changes to **Fluento** will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.0.0] - 2026-12-08

### Added
- Supersampled BLUE Bolt adaptive Android launcher icon (`mipmap-anydpi-v26`, legacy mipmaps, Web PWA icons) and `docs/fluento_icon.svg`.
- Signed Android release APK (`arm64-v8a`, `armeabi-v7a`, `x86_64`, `universal`) & AAB pipeline via `ANDROID_KEYSTORE_*` secrets.

### Changed
- Cleaned up `README.md` hero branding to use `docs/fluento_icon.svg` and removed broken placeholder screenshot links.

## [0.1.0] - 2026-12-08

### Added
- Phase 0: Project scaffold, BLUE Design System (`Bolt` mascot, light/dark themes, RTL & LTR golden tests, Gallery screen), community files, roadmap issues, and GitHub Actions CI/CD workflows.
- Phase 1: Pure Dart domain engines (XP, hearts, streaks, 10-tier leagues, 47 achievements, quests, crowns, SM-2 SRS, adaptive CEFR placement, pronunciation scoring), 23-table Drift SQLite schema + DAOs + idempotent seeder + JSON backup/restore + rolling file logger, Python content pipeline + full v1 content pack (`6` units, `30` skills, `180` lessons, `1,260` exercises, `1,200` vocab items, `2,500` sentences, `6` roleplays), and `ARCHITECTURE.md` / `CONTENT_SCHEMA.md` / `GAME_RULES.md`.
- Phase 2: Branded Splash screen with auto-seeding, 4-step RTL-aware Onboarding (Urdu/Hindi/Arabic/Pashto/Bengali), 15-question adaptive CEFR Placement Test, winding Duolingo-style Home Learning Path across 6 units & 30 skills, multilingual Grammar Guidebooks, Jump-Ahead unit tests, Multi-Profile switcher, and typed `go_router` bottom-nav shell.
- Phase 3: Offline-first Audio/TTS/SFX/Speech service layer (`lib/core/audio/`) and full Lesson Player (`LessonController` with exact mid-lesson state restore, mistake re-queueing, 0-hearts modal, local issue reporting, celebration + Words Learned tap-to-hear summary) plus all 12 standalone interactive exercise widgets.
- Phase 4: Gamification Hub (`ShopScreen` with Streak Freeze & Bolt outfits, `QuestsScreen`, 30-participant `LeagueScreen`, 47-badge `AchievementsScreen`, `StreakHeartsHubScreen`) and SM-2 SRS `PracticeHubScreen` (`SrsReviewScreen`, `WordsCollectionScreen`, `WordDetailScreen`).
- Phase 5: Offline English <-> Urdu/Hindi/Arabic/Pashto/Bengali phrasebook & morphological translator (`OfflineTranslationEngine`), SQLite-cached optional dictionary lookup, and `TranslatorScreen` with instant RTL swap & TTS playback.
- Phase 6: 3-Tier Privacy-First AI Tutor (`MistakeDiffEngine`, Tier 1 offline grammar/diff tutor, Tier 2 BYOK Gemini & Groq with `flutter_secure_storage`, Tier 3 on-device LLM scaffold behind feature flag) and 6 interactive roleplay scenarios.
- Phase 7: 6-language ARB/l10n localization (`en`, `ur`, `hi`, `ar`, `ps`, `bn`), daily offline notifications (`FlutterReminderService`), `StatsScreen` (`fl_chart` 7-day XP, 84-day streak heatmap, SRS forecast), `ShareProgressScreen` card PNG export, offline `QrProgressScreen`, JSON/SQLite backup & restore, `ProfileScreen`, and `SettingsScreen`.
- Phase 8: End-to-end integration journey test suites (`integration_test/app_journey_test.dart`, `test/integration_journeys_test.dart`), release build verification, and `v0.1.0` launch readiness docs.
