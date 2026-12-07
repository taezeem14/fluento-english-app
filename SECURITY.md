# Security Policy

## Privacy & Local-First Guarantee

Fluento is designed to be **100% offline-first and privacy-preserving**:
- Zero Firebase, zero analytics, zero telemetry, zero ads.
- All learner profiles, progress, SRS cards, and settings stay strictly on-device in SQLite (Drift).
- Optional network features (Tier 2 BYOK AI Tutor, optional online dictionary lookup, optional ML Kit language pack download) are strictly opt-in.
- Optional AI API keys (Gemini / Groq) are stored **only** in `flutter_secure_storage` (Android Keystore / iOS Keychain) and are never logged or exported in backups.
- Android `network_security_config.xml` explicitly disallows cleartext HTTP traffic.

## Supported Versions

| Version | Supported |
| ------- | --------- |
| 0.1.x   | Yes       |

## Reporting a Vulnerability

Please **do not** open a public GitHub issue for security vulnerabilities.

Instead, report vulnerabilities privately via GitHub Security Advisories on `taezeem14/fluento-english-app`, or email the maintainer listed in git commits. Include:
1. A clear description of the vulnerability and impact.
2. Steps to reproduce or a proof-of-concept.
3. Suggested remediation, if any.

We aim to acknowledge reports within 48 hours and provide a fix timeline within 7 days.
