# 06 - Privacy, Local Data and Accounts

Resolves GDD TODO 10. Decision for v1 and v2.

## Decision

- **Local only.** All data lives in one SQLite file per profile under Godot's `user://` directory. The application opens no network connection in v1 or v2.
- **No accounts.** A profile is created on first launch with a random id. Several local profiles are allowed on one device.
- **No personal data collected.** No name, email, age, gender or device identifier. An optional display name is local and never required. Age-based adaptation (10.8) is deferred to v3 for this reason.
- **No telemetry, no crash reporting, no analytics service.**
- **User controls** (F12.2): export my data to JSON, delete my profile, reset difficulty state, reset progression. Each is one tap with one confirmation.
- **Wording.** The product never uses the words IQ, diagnosis, disorder, decline, dementia or clinical. The self-index is described as "compared with your own baseline".

## Consequences

- Population norms, leaderboards and cross-device sync are impossible in v1 and v2. They are listed in v3, and only cloud sync and leaderboards survive the coding-only rule.
- Backups are the user's responsibility; the export button is the backup.
- Reinstalling the app may remove `user://` on some platforms. The onboarding states this once.

## v3 preconditions (if cloud sync is built)

- Opt-in per profile, off by default.
- Sync carries only the tables in `05_data_schema.md`; still no personal data.
- A privacy notice is written before the first network call is coded.
