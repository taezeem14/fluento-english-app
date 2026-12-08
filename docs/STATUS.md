# Fluento Build Status

> Last updated: Release v1.1.0 (10 Units, 5-Language & Hybrid API + Neural TTS Upgrade)
> Repository: https://github.com/taezeem14/fluento-english-app

## Phase Progress

| Phase | Scope | Status | Roadmap Issue |
| --- | --- | --- | --- |
| Phase 0 | Project scaffold, BLUE Design System, repo, templates, CI/CD, docs | Complete | [#1](https://github.com/taezeem14/fluento-english-app/issues/1) |
| Phase 1 | Drift DB, migrations, seeding, domain logic + tests, Python content pipeline | Complete | [#2](https://github.com/taezeem14/fluento-english-app/issues/2) |
| Phase 2 | Onboarding, multi-profile, adaptive placement test, Home path, GoRouter | Complete | [#3](https://github.com/taezeem14/fluento-english-app/issues/3) |
| Phase 3 | Lesson Player & all 12 exercise widgets + state restore | Complete | [#4](https://github.com/taezeem14/fluento-english-app/issues/4) |
| Phase 4 | Gamification (hearts, streaks, gems, shop, quests, leagues, 40+ achievements) & SRS Practice Hub | Complete | [#5](https://github.com/taezeem14/fluento-english-app/issues/5) |
| Phase 5 | Audio/TTS, speaking scoring, listening, offline translator & dictionary | Complete | [#6](https://github.com/taezeem14/fluento-english-app/issues/6) |
| Phase 6 | AI Tutor Tiers 1 & 2 (BYOK Gemini/Groq), Tier 3 scaffold & 6 roleplays | Complete | [#7](https://github.com/taezeem14/fluento-english-app/issues/7) |
| Phase 7 | Notifications, JSON/SQLite backup, QR share, Stats charts, Settings, a11y & ARB localization | Complete | [#8](https://github.com/taezeem14/fluento-english-app/issues/8) |
| Phase 8 | Performance optimization, integration tests, release config & launch | Complete | [#9](https://github.com/taezeem14/fluento-english-app/issues/9) |

## Completed

- Public GitHub repository `taezeem14/fluento-english-app` created via GitHub MCP.
- Roadmap issues (#1–#10) and labels created.
- Community health files (`LICENSE`, `SECURITY.md`, `CODE_OF_CONDUCT.md`, `CONTRIBUTING.md`, `CHANGELOG.md`, `ATTRIBUTIONS.md`, `CODEOWNERS`, Dependabot, PR & issue templates).
- GitHub Actions CI/CD workflows (`ci.yml`, `build-apk.yml`, `nightly.yml`, `content-pipeline.yml`).
- Bundled offline SIL OFL fonts (Nunito + Noto Nastaliq Urdu) and original CC0 SFX chimes.
- Gamification (`ShopScreen`, `QuestsScreen`, `LeagueScreen`, `AchievementsScreen`, `StreakHeartsHubScreen`), SRS `PracticeHubScreen` + `WordsCollectionScreen`, offline Translator + cached Dictionary, 3-Tier AI Tutor + 6 Roleplays, 6-language ARB localization, daily reminders, QR/JSON/SQLite backup, `StatsScreen`, `ProfileScreen`, and `SettingsScreen`.
- End-to-end integration journey suites (`integration_test/app_journey_test.dart` and `test/integration_journeys_test.dart`) covering onboarding + placement + lesson completion, 100% airplane-mode bundled lesson + translator, JSON backup export/reset/import restore, and mid-lesson snapshot kill/resume.

## Stubbed

- **AI Tutor Tier 3 (`on_device_llm`)**: Intentionally behind the `tier3_on_device_llm_enabled` feature flag (`flavour/model slot` ready for local GGUF/llama/MediaPipe runtime in a future release), falling back cleanly to Tier 1 Offline Rule Tutor.
- **Voice Input / Cloud AI outside offline core**: Graceful no-op/skip behavior when speech recognizer plugin or network is unavailable.

## Known Issues

- None currently tracked.

## Manual Steps Required by Maintainer (`@taezeem14`)

1. **Add GitHub Repository Topics** (GitHub Settings > About): `flutter`, `dart`, `english-learning`, `duolingo-clone`, `offline-first`, `urdu`, `language-learning`, `gamification`, `android`, `riverpod`, `drift`.
2. **Enable Branch Protection on `main`**: Require pull requests and require the `CI` workflow checks (`Flutter Analyze & Test`, `Python Pipeline Lint & Tests`, `Validate Content Packs Schema`) to pass before merging.
3. **Add 4 Android Release Signing Secrets** (Settings > Secrets and variables > Actions):
   - `ANDROID_KEYSTORE_BASE64`
   - `ANDROID_KEYSTORE_PASSWORD`
   - `ANDROID_KEY_ALIAS`
   - `ANDROID_KEY_PASSWORD`
4. **Cut Your First Production Release Tag** once signing secrets are added:
   ```bash
   git tag v1.0.0 && git push origin v1.0.0
   ```
5. **(Optional) Run the Live Content Pipeline** via GitHub Actions > `Content Pipeline` or locally (`python tools/content_pipeline/build_pack.py --fetch-remote`) to pull fresh Tatoeba/Dictionary/Datamuse datasets.
