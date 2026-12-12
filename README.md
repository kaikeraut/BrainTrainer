# MemoryGame

A mental-performance training system built on the frozen GDD (`MemoryGame_GDD_Frozen_Framework_v1.0.docx`) and the scope in `MemoryGame_Scope_v1.0.md`. Design documents live in `design/`; this folder is also the Godot 4.6 project.

## Layout

| Path | What |
|---|---|
| `project.godot` | Godot 4.6 project (GL Compatibility renderer) |
| `engine/` | TaskSpec loader, DifficultyEngine, TaskRunner, SessionPlanner, Store and Profile autoloads, generators, scorers |
| `presentations/` | Presentation contract, generic `choice_card` and `keyset_stream`, `grid_classic`, and stimulus renderers under `stimuli/` |
| `ui/` | Main menu, session host, summary, profile and assessments, reports, settings |
| `tasks/` | TaskSpec JSON files (validated by `tools/validate_taskspec.py`) |
| `schema/`, `data/`, `design/`, `tools/` | Design-time files, ignored by Godot via `.gdignore` |
| `tests/` | Headless test scenes |

## Run the game

Desktop (portrait phone-ratio window):

```
D:\Vineet\RnD\Godot_v4.6.3-stable_win64.exe\Godot_v4.6.3-stable_win64.exe --path D:\Vineet\RnD\BrainTrainer
```

Android (debug APK, arm64; SDK in `D:\Android\sdk`, JDK 25, debug keystore in `%APPDATA%\Godot\keystores`):

```
D:\Vineet\RnD\Godot_v4.6.3-stable_win64.exe\Godot_v4.6.3-stable_win64_console.exe --headless --path . --export-debug "Android" build/MemoryGame-debug.apk
adb install -r build/MemoryGame-debug.apk
```

Pick a session length and a check-in, press Start. Trial data is written under `%APPDATA%\Godot\app_userdata\MemoryGame\data\` as JSON Lines (`trials.jsonl`, `task_runs.jsonl`, `sessions.jsonl`) plus `state.json`.

## Run the tests

```
powershell -File tools/run_tests.ps1
```

| Test scene | Covers | Time |
|---|---|---|
| `tests/sim_test.tscn` | Scorer, DifficultyEngine worked example from design/04, TaskRunner with a simulated player, storage rows, profile persistence, SessionPlanner | seconds |
| `tests/ui_smoke_test.tscn` | The real `grid_classic` presentation driven as a black box for one round | about 1 min |
| `tests/session_flow_test.tscn` | Session scene end to end in four phases: normal session, End session mid-trial, time running out, reminder instructions on the fourth play. `MG_FLOW_START=D MG_FLOW_ONLY=1` runs one phase | about 4 min |
| `tests/assessment_test.tscn` | Ability index math, ladder and fixed-block assessments, skill profile, reassessment status | about 1 min |
| `tests/planner_test.tscn` | Multi-task planner: unlocks, budget fit, variety, challenge slot, presentation rotation, achievements | seconds |
| `tests/task_conformance_test.tscn` | Every task in `tasks/manifest.json` with an oracle player: training, weak player, assessment, stored rows | about 2 min |
| `tests/presentation_conformance_test.tscn` | Every presentation of every task driven in real time through its own input path | about 5 min |

Set `MG_TASKS=id1,id2` to restrict the two conformance tests to some tasks.

## Screenshots without a phone

`tests/screenshot_tool.tscn` renders screens to PNG files (run without `--headless`; it opens a window briefly):

```
D:\Vineet\RnD\Godot_v4.6.3-stable_win64.exe\Godot_v4.6.3-stable_win64_console.exe --path . --resolution 450x800 res://tests/screenshot_tool.tscn
```

Default: the five UI screens. Set `MG_SHOTS=task:flanker_search,task:stroop_gonogo` to capture a task's instructions overlay and its first stimulus with options instead. Files go to `%APPDATA%\Godot\app_userdata\MemoryGame\shots\`.

## Validate task specs

```
python -I tools/validate_taskspec.py
```
