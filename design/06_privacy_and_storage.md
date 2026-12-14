# 06 - Privacy, Local Data and Accounts

Resolves GDD TODO 10. Decision for v1 and v2.

## Decision

- **Local only.** All data lives in one SQLite file per profile under Godot's `user://` directory. The application opens no network connection in v1 or v2.
- **No accounts.** A profile is created on first launch with a random id. Several local profiles are allowed on one device: since 13 Dec up to 4 people, each with their own folder under `user://data/people/` (see 05).
- **Personal data kept to a first name and an age.** Changed on 13 Dec (user decision): each person gives a first name (required, to tell people apart) and an age in years (6 to 99), which sets Number Sprint's age band (10.8, moved to v1 for that task only). Both stay on the phone. No email, birth date, gender or device identifier.
- **Optional passcode per person.** 4 digits on the app's own pad, stored as a salted, iterated SHA-256 hash, never as digits. It keeps family members out of each other's progress; it is not strong security, since four digits are few and the files sit on the phone. Five wrong tries wait 30 s. A forgotten passcode: the owner clears another person's; the owner's own can only be solved by deleting the owner and their progress.
- **No telemetry, no crash reporting, no analytics service.**
- **User controls** (F12.2): export my data to JSON, delete my profile, reset difficulty state, reset progression. Each is one tap with one confirmation. Built so far: delete a person (Settings > People, asks first) and the owner's Erase all data (asks first).
- **Wording.** The product never uses the words IQ, diagnosis, disorder, decline, dementia or clinical. The self-index is described as "compared with your own baseline".

## Consequences

- Population norms, leaderboards and cross-device sync are impossible in v1 and v2. They are listed in v3, and only cloud sync and leaderboards survive the coding-only rule.
- Backups are the user's responsibility; the export button is the backup.
- Reinstalling the app may remove `user://` on some platforms. The onboarding states this once.

## v3 preconditions (if cloud sync is built)

- Opt-in per profile, off by default.
- Sync carries only the tables in `05_data_schema.md`; still no personal data.
- A privacy notice is written before the first network call is coded.
