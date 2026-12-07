# Changelog

All notable changes to **Fluento** will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- Phase 0: Project scaffold, BLUE Design System (`Bolt` mascot, light/dark themes, RTL & LTR golden tests, Gallery screen), community files, roadmap issues, and GitHub Actions CI/CD workflows.
- Phase 1: Pure Dart domain engines (XP, hearts, streaks, 10-tier leagues, 47 achievements, quests, crowns, SM-2 SRS, adaptive CEFR placement, pronunciation scoring), 23-table Drift SQLite schema + DAOs + idempotent seeder + JSON backup/restore + rolling file logger, Python content pipeline + full v1 content pack (`6` units, `30` skills, `180` lessons, `1,260` exercises, `1,200` vocab items, `2,500` sentences, `6` roleplays), and `ARCHITECTURE.md` / `CONTENT_SCHEMA.md` / `GAME_RULES.md`.
- Phase 2: Branded Splash screen with auto-seeding, 4-step RTL-aware Onboarding (Urdu/Hindi/Arabic/Pashto/Bengali), 15-question adaptive CEFR Placement Test, winding Duolingo-style Home Learning Path across 6 units & 30 skills, multilingual Grammar Guidebooks, Jump-Ahead unit tests, Multi-Profile switcher, and typed `go_router` bottom-nav shell.
- Phase 3: Offline-first Audio/TTS/SFX/Speech service layer (`lib/core/audio/`) and full Lesson Player (`LessonController` with exact mid-lesson state restore, mistake re-queueing, 0-hearts modal, local issue reporting, celebration + Words Learned tap-to-hear summary) plus all 12 standalone interactive exercise widgets.
