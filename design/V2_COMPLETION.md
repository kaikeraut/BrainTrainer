# V2 implementation and verification

V3 is on hold. Phone installation and manual device review are deferred.

## Implemented
- Seven-day Reports summary and previous-seven-day comparison.
- Achievement history with available earned dates.
- Category Fluency, unlocked at level 20. Typed, case-insensitive answers from a visible offline practice vocabulary. Repeats do not score and the clock continues.
- Remember the Cue, unlocked at level 21. An intended action is encoded before distracting questions, then recalled when its cue appears. The summary separately counts intended actions completed.
- Spaced Grid Recall, unlocked at level 22. Named patterns return after 1, 3 and 7 days. A miss restarts the interval. Two new patterns per local day. Extra practice leaves scheduling unchanged. Home shows due reviews and automatic planning prioritizes them.
- Deductive Reasoning, unlocked at level 16. Three stages of explicit implications.
- Quantitative Reasoning, unlocked at level 17. Totals, unit prices, rates, ratios and percentage reductions.
- Logical Reasoning, unlocked at level 18. Unique orderings derived from a chain of clues.
- Tower Planning, unlocked at level 19. Visual towers with three to five disks. Choose a first move that starts a shortest legal solution. All equally optimal moves are accepted.
- Left-handed response layouts for choice cards, timed choices and keyset streams. Spatial stimulus grids keep their geometry.
- Accessibility audit. Existing reduced-motion guards cover decorative celebrations and card flips. Timed stimuli and countdowns preserve their measurement timing. Existing touch targets and textual feedback are retained.
- Personalization audit. Saved difficulty and adaptation remain per profile, new stage games preserve earned stages, pacing uses the player's own history, and due grids receive planning priority. No population comparisons or new profiling rules.
- Corrective and delayed feedback audit. Explanations follow missed reasoning answers; game and session results retain answer counts, difficulty and scores. No new delay changes existing task timing.
- Content expansion gate in tools/validate_content.py, alongside TaskSpec validation and gameplay tests.
- SQLite 4.8 backend for Windows x86_64 and Android arm64, with transactional migration and payload verification. Ordered history and per-profile state retain JSON recovery mirrors. State replacement is atomic. Corrupt database headers are preserved before rebuilding. Missing mirrors and corrupt state can recover from SQL.

## Recommended defaults and boundaries
- Category Fluency uses a finite practice vocabulary, not unrestricted English-word validation. This is explained before play.
- Tower Planning trains the choice of an optimal first move, rather than requiring a full tower to be moved manually.
- Remember the Cue is an in-session cognitive exercise, not a personal reminder application.
- SQLite retains recovery mirrors, so storage usage increases. No original history is deleted during migration.
- The completed V2 source release is version 1.12.0, Android build 22.
- Existing profile ring artwork is unchanged.

## Verification
- Task specifications and content banks validated.
- Gameplay tests cover the new reasoning games, typed answers, adaptation, omissions and feedback.
- Supplemental tests cover prospective cues, spaced intervals, wrong-answer resets, extra practice, optimal tower successors, SQL order, profile isolation, reload, erasure and recovery.
- Four copied iQOO profiles were migrated locally. XP, existing achievements, history, assessments and settings were preserved. Vineet's 53,722 XP resolves to level 42 with 1,472 XP toward the next level.
- All 25 regression scenes passed, with failed legacy game-count assertions updated and the affected cases rerun.
- Android review APK built and signed. The arm64 SQLite library and license were verified inside the package.
- Review APK: build/Avadhan-V2-review-debug.apk. The earlier local review APK is version 1.11.1. It predates the 1.12.0 source release.

## Deliberately deferred
- Phone installation and manual iQOO review.
- V3, including accounts, cloud sync, leaderboards, localization, broader age/ability adaptation, motor accessibility and The Last Tank integration.
