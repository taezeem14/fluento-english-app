# Contributing to Fluento

Thank you for helping make free, offline-first English learning accessible for Urdu, Hindi, Arabic, Pashto, and Bengali speakers!

## Quick Start

1. Install Flutter matching `.flutter-version` (`3.41.3`).
2. Clone the repo and install dependencies:
   ```
   flutter pub get
   dart run build_runner build --delete-conflicting-outputs
   ```
3. Verify everything passes before making changes:
   ```
   dart format --output=none --set-exit-if-changed .
   flutter analyze
   flutter test
   ```

## Branching & Commit Rules

- Branch off `main` using descriptive names: `feat/...`, `fix/...`, `docs/...`, `content/...`, `ci/...`.
- Use **Conventional Commits**:
  - `feat: add speaking exercise word-level highlighting`
  - `fix: handle RTL word bank ordering in Urdu`
  - `docs: update GAME_RULES.md with combo XP formula`
  - `content: fix Urdu translation in unit 2 lesson 3`
  - `test: add golden tests for dark RTL lesson nodes`
  - `ci: cache Gradle wrapper in release workflow`
- Open a Pull Request targeting `main` and fill out the PR checklist.

## Contributing Translations or Content

Notice an awkward Urdu/Hindi/Arabic/Pashto/Bengali translation or a missing grammar tip?
- Open a **Content / Translation Issue** using our issue template.
- Or update the seed/content pipeline in `tools/content_pipeline/` and validate all packs with `pytest` and JSON Schema validation.

## Quality Checklist

- Zero `flutter analyze` warnings or infos (`very_good_analysis` strict rules).
- Domain layer (`lib/features/*/domain/`) must have **zero Flutter imports**.
- All UI widgets must support **both LTR and RTL**, **light and dark modes**, **48dp minimum tap targets**, and **Semantics labels**.
- No Firebase, no tracking SDKs, no hardcoded secrets, and no third-party trademarked assets.
