# Avadhan (project MemoryGame)

Avadhan, "Tune your mind": a mental-performance training system built on the frozen GDD (`MemoryGame_GDD_Frozen_Framework_v1.0.docx`) and the scope in `MemoryGame_Scope_v1.0.md`. Design documents live in `design/`; this folder is also the Godot 4.6 project.

## Layout

| Path | What |
|---|---|
| `project.godot` | Godot 4.6 project (GL Compatibility renderer) |
| `engine/` | TaskSpec loader, DifficultyEngine, TaskRunner, SessionPlanner, Store, People and Profile autoloads, generators, scorers; plain words for players: setting values and results in each game's own unit (`plain_units.gd`) and what Profile, the skill pages and the summary say (`skill_view.gd`) |
| `presentations/` | Presentation contract, generic `choice_card` and `keyset_stream`, `grid_classic`, and stimulus renderers under `stimuli/` |
| `ui/` | Launch, welcome, Home with the tab bar, session host and HUD (with the Difficulty bar), summary, profile, a page for each skill (`skill.tscn`), assessments, reports, settings; people on one phone: Who's playing, passcode, People, a person's page |
| `ui/kit/` | Avadhan theme (`ui_style.gd`, dark only, Godot's built-in font), component builders (`ui.gd`), tab bar, drawn icons, bars, dots, switch, Reports' charts (`ui_charts.gd`); `brand.gd` autoload applies the theme |
| `ui/brand/` | Brain sunrise logo, `icon.svg` source art, Android launcher layers and boot splash (made by `tools/make_brand_svgs.py` and `tools/export_icons.gd`) |
| `tasks/` | TaskSpec JSON files (validated by `tools/validate_taskspec.py`) |
| `data/` | `skills.json` (the skill table) and `skill_texts.json` (the approved texts of the skill pages), read by the app |
| `schema/`, `design/`, `tools/` | Design-time files, ignored by Godot via `.gdignore` |
| `tests/` | Headless test scenes |

## Run the game

Desktop (portrait phone-ratio window):

```
D:\Vineet\RnD\Godot_v4.6.3-stable_win64.exe\Godot_v4.6.3-stable_win64.exe --path D:\Vineet\RnD\BrainTrainer
```

Android (debug APK, arm64; SDK in `D:\Android\sdk`, JDK 25, debug keystore in `%APPDATA%\Godot\keystores`):

```
D:\Vineet\RnD\Godot_v4.6.3-stable_win64.exe\Godot_v4.6.3-stable_win64_console.exe --headless --path . --export-debug "Android" build/Avadhan-debug.apk
adb install -r build/Avadhan-debug.apk
```

The app opens on the launch screen, then Welcome on the first run, then Home. Pick a session length and a check-in, press Start session. Data is written under `%APPDATA%\Godot\app_userdata\Avadhan\data\`: `people.json` lists the people on the device, and each person's folder `people\<id>\` holds JSON Lines (`trials.jsonl`, `task_runs.jsonl`, `sessions.jsonl`, `assessments.jsonl`, `ability.jsonl`) plus `state.json` and `settings.json`.

Levels and rewards use `engine/levels.gd`. The current level and XP toward the next level are saved separately from lifetime XP. The first load of an older profile recalculates its level from lifetime XP using the current curve and preserves previously unlocked games. Profile can replace the initial with a photo. Each person's optional `photo.json` stores a square of up to 512 pixels per side and a zoom setting. Removing a photo or deleting the person removes that copy.

## Run the tests

```
powershell -File tools/run_tests.ps1
```

| Test scene | Covers | Time |
|---|---|---|
| `tests/names_faces_test.tscn` | Names and Faces at level 16, randomized groups, stage changes across sessions, introductions, recall, expiry and review. Set `MG_SHOTS=faces` with a graphical Godot run to capture the screens in `build/`. | about 15 s |
| `tests/flip_match_test.tscn` | Flip and Match at level 17, four board sizes, matching, replay, scoring and expiry. Set `MG_SHOTS=flip` to capture boards and results in a graphical run. | about 8 s |
| `tests/levels_test.tscn` | XP thresholds and carry, old saves, reward frames, photo editing and isolation, level displays and celebrations | seconds |
| `tests/sim_test.tscn` | Scorer, DifficultyEngine worked example from design/04, TaskRunner with a simulated player (also a replay: rounds until Done, and an X in round 2), storage rows, profile persistence, SessionPlanner | seconds |
| `tests/back_nav_test.tscn` | Android back and Esc through the real scenes: Home, Welcome and launch close the app, every other page goes one step back, back in a game opens "End session?" (clock stops, the item on screen is dropped and replaced after Keep playing), an assessment part says it won't count; leaving the app during a game (pause and focus-loss notifications) opens the same sheet, with no engine error | about 1 min |
| `tests/touch_test.tscn` | Touch sent the way Android sends it: nothing on a scrolling page keeps a drag from it; a drag from any of 33 spots moves Games and Assessments; a drag that starts on Play moves the page and does not start the game; taps still press, also with a 6 px wobble; page-changing taps log no engine error; the instructions page before a game lets a drag through | about 1 min |
| `tests/people_test.tscn` | People on one phone: up to 4 people with their own folders, names, ages (counting up by themselves) and passcodes (hash only, 5 wrong tries wait 30 s); the owner; moving a single-person install into person 1 (and finishing a move cut short); Number Sprint's age bands and a new baseline on a new band; Welcome, About you, Who's playing, the passcode page, Switch person, Settings > People, adding, editing, deleting and erasing through the real scenes | about 20 s |
| `tests/ui_smoke_test.tscn` | The real `grid_classic` presentation driven as a black box for one round; every screen builds; settings, colours, the 20-minute lock, locked tasks, the Games list, and Stroop's grey rule (card line, feedback, sample word) | about 1 min |
| `tests/session_flow_test.tscn` | Session scene end to end in eight phases: a new player's session opening with a baseline part, the remaining parts from Assessments, End session mid-trial (the end screen counts the seconds answered), time running out, reminder instructions on the fourth play, a replay from Games (two rounds, then Done), End session before the first answer (straight back Home, nothing counts), a Choose games session that runs out of time (each picked game still gets its round). Throughout, the game screen's titles ("Game 1 of 3", "Assessment · part 1 of 3") and a Difficulty bar that always shows the game's real difficulty, never during an assessment (14 Dec). `MG_FLOW_START=F MG_FLOW_ONLY=1` runs one phase | about 5 min |
| `tests/assessment_test.tscn` | Ability index math, ladder and fixed-block assessments, the three 1-minute parts (climbs across parts, pooled blocks), skill profile, reassessment status | about 1 min |
| `tests/planner_test.tscn` | Multi-task planner: unlocks by player level, budget fit, variety, challenge slot, presentation rotation, achievements; round 8: picked games (order, rounds filling the time, minutes needed, pace from past games) | seconds |
| `tests/task_conformance_test.tscn` | Every task in `tasks/manifest.json` with an oracle player: training, weak player, a three-part assessment, stored rows | about 3 min |
| `tests/presentation_conformance_test.tscn` | Every presentation of every task driven in real time through its own input path | about 5 min |
| `tests/reports_test.tscn` | Round 7 engine (14 Dec): each game measured against its own starting point, stopped games, results in each game's own unit, minutes from time on screen, plain setting names, every changed setting, Mental Rotation's harder levels, the skill texts | seconds |
| `tests/wording_test.tscn` | Round 7 screens (14 Dec): the round page and the end of a game with the numbers from the 14 Dec games, the difficulty card going up, down and steady, the assessment pages, the confidence sheet, the new words on Home, Assessments, the end of a session, Welcome and Games; no page may still say task, trial, baseline, check-up, index or calibration | seconds |
| `tests/howto_test.tscn` | Round 8 (15 Dec): every game's 4 how-to-play cards, their words ({steps} filled) and pictures; Back, Next, Got it and Skip; the "seen" flags per person; on a real game screen the cards come first the first time and How to play shows them again | seconds |

Set `MG_TASKS=id1,id2` to restrict the two conformance tests to some tasks.

## Screenshots without a phone

`tests/screenshot_tool.tscn` renders screens to PNG files (run without `--headless`; it opens a window briefly):

```
D:\Vineet\RnD\Godot_v4.6.3-stable_win64.exe\Godot_v4.6.3-stable_win64_console.exe --path . --resolution 540x960 res://tests/screenshot_tool.tscn
```

Default: a scripted 10-minute training session for a new player in a scratch data folder (`flow_part_*`: the opening baseline part and its "Part 1 of 3 done" page, answered with Later; then `flow_*`: instructions, stimulus, feedback, confidence sheet, between rounds, task complete), a Stroop replay from Games (`replay_*`: instructions with the grey sample word, a grey word, a colour tapped on grey, the End session? sheet that back opens, the round page with Another round / Done), the people pages for three sample people in a scratch folder (`people_*`: Who's playing, the passcode page, People, Add person, a person's page opened by the owner, Profile, the questions after the update, About you) and then every screen (launch, welcome, main, profile, assess, reports, settings, about, games, summary with sample data, `summary_free` after a replay). The script never presses "See summary" or "Done": that scene change would free the tool itself. Screens picked on their own show an empty profile: the tool never chooses one of the people on this computer (13 Dec). Round 7 (14 Dec) adds three modes that run only when picked: `real` (Profile, the skill pages, Reports, Home, Assessments, Games, the end of a session and Welcome as whole pages, from a copy of a phone's data put in `user://shots_real`: its `people.json` and `people\`), `game_real` (the round page, the end of a game and a steady card with the numbers from the 14 Dec games, inside a session's HUD) and `assess_end` (the end of part 1 and of a whole assessment); `flow` also saves `flow_arrow`, the Difficulty bar with its arrow. Set `MG_SHOTS=main,task:flanker_search` to pick; `task:<id>` captures a task's assessment instructions and first stimulus. Files go to `%APPDATA%\Godot\app_userdata\Avadhan\shots\`.

Screens are mounted on the root window, not under the tool's own node: a plain Node parent stops Godot's theme inheritance, and the shots would show default styling.

## Brand assets

```
python -X utf8 tools/make_brand_svgs.py
D:\Vineet\RnD\Godot_v4.6.3-stable_win64.exe\Godot_v4.6.3-stable_win64_console.exe --headless --path . --script res://tools/export_icons.gd
```

The first writes the SVGs (logo, `icon.svg`, adaptive icon layers); the second rasterises the Android launcher PNGs (432 px layers, 192 px legacy) and the 256 px boot splash.

## Validate task specs

```
python -I tools/validate_taskspec.py
```

## V2 completion

See [V2 implementation checklist](design/V2_COMPLETION.md) and [V2 audit](design/V2_AUDIT.md) for new games, defaults, storage recovery and deferred device review. Validate content with python tools/validate_content.py before running the regression suite.

## Route Planner

Route Planner is an untimed planning game unlocked at level 23. It is available from Games and appears in Profile and Reports after play. See [Route Planner rules and integration](design/ROUTE_PLANNER.md). Phone installation and other V3 work remain deferred.
