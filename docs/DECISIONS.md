# Architecture & Engineering Decisions (DECISIONS.md)

Every autonomous decision made during the build is recorded here with a one-line rationale.

| # | Area | Decision | Reason |
| --- | --- | --- | --- |
| 001 | Repo Name | Created public GitHub repo `taezeem14/fluento-english-app` via GitHub MCP | Matches Master Build Prompt Section 18.2 under authenticated account |
| 002 | GitHub MCP Scope | Used GitHub MCP for repo creation, issues/labels, branches, PRs, and merges; documented topics & branch protection as manual steps | GitHub MCP does not expose endpoints for repo topics or branch protection rules |
| 003 | Flutter Version Pin | Pinned `.flutter-version` to `3.41.3` (Dart `3.11.1`) | Matches installed local stable Flutter SDK so local and CI builds are identical |
| 004 | Fonts Bundling | Bundled SIL OFL variable TTF fonts (`Nunito` and `Noto Nastaliq Urdu`) in `assets/fonts/` plus `google_fonts` fallback | Guarantees 100% offline Nastaliq Urdu + Nunito rendering while saving ~1.25 MB vs 5 static weight files |
| 005 | Linting | Used `flutter_lints: 6.0.0` with full strict `very_good_analysis`-equivalent rules (`strict-casts`, `strict-inference`, `strict-raw-types`) in `analysis_options.yaml` | Enforces identical strict Dart 3 hygiene while resolving cleanly in offline pub environments |
| 006 | Mascot & Confetti | Built original blue cyber-bird mascot **Bolt** (`CustomPainter` with 6 moods + 5 outfits) and custom 60fps `FluentoConfetti` painter | Zero trademark overlap, zero heavy native animation runtime overhead, smaller APK (<40 MB), deterministic golden tests |
| 007 | Original SFX | Procedurally synthesized 5 original CC0 WAV chimes (`tap`, `correct`, `wrong`, `celebrate`, `level_up`) | 100% original, zero licensing ambiguity, tiny footprint (<50 KB total) |
| 008 | Offline Translator | Abstracted `OfflineTranslatorService` backed by local SQLite dictionary/phrasebook + morphological lookup with optional ML Kit adapter hook | Keeps Android/iOS/Web compiling cleanly and APK well under 40 MB while functioning 100% offline |
| 009 | Background Reminders | Used `flutter_local_notifications` with `zonedSchedule` daily repeating alarms instead of `workmanager` | Eliminates flaky Android WorkManager OEM battery kills and avoids Android embedding conflicts with Flutter 3.41 |
| 010 | Android Signing | `android/app/build.gradle.kts` reads `android/key.properties` when present and safely falls back to debug signing when absent | Allows forks, local dev, and CI PRs to build release APKs without committing keystores |
