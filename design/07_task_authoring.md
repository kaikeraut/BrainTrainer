# 07 - How to add a task

A task is data plus three small pieces of code. Nothing in `engine/` or `ui/` changes when a task is added.

## Files per task

| File | Purpose |
|---|---|
| `tasks/<id>.json` | The TaskSpec (schema in `schema/taskspec.schema.json`, rules in `03_taskspec_schema.md`). Must pass `python -I tools/validate_taskspec.py`. |
| `engine/generators/<generator.type>.gd` | `static func generate(d: Dictionary, params: Dictionary, rng: RandomNumberGenerator, ctx: Dictionary = {}) -> Dictionary`. Deterministic from `(d, rng seed)`. `ctx` is one Dictionary per run for stream history (see `nback_stream.gd`). |
| `presentations/stimuli/<kind>.gd` | Only if the stimulus needs a new look. A `Control` with `func set_stimulus(stim: Dictionary) -> void`; draw in `_draw()` or with child nodes. It must never read `stim.expected`. Existing kinds: `text`, `stroop`, `nback`. |
| `tests/` | Nothing per task: `task_conformance_test` and `presentation_conformance_test` pick up every task in `tasks/manifest.json` automatically. |

The id must already be listed in `tasks/manifest.json`.

## What the generator returns

```
{
  "kind": "<renderer>",         # presentations/stimuli/<kind>.gd; omit for "text"
  "expected": ...,              # the answer; shape depends on response.type (below)
  "is_target": true,            # false on no-go / non-target trials (used for d-prime)
  "item_count": 1,              # items the player must produce (sequence/set length)
  "options": ["a", "b"],        # choice ids shown as buttons (choice/go_nogo/set); omit to use input.options
  "option_labels": {"a": "A"},  # optional per-trial labels
  "exposure_ms": 800,           # how long the stimulus stays visible; 0 = until response
  "prompt": "...", "status": "...",   # optional small texts
  ...any fields the renderer needs (text, color, position, ...)
}
```

| response.type | expected | scorer | presentation |
|---|---|---|---|
| `sequence` | Array of ints in order | `sequence_scorer` | `spatial_span/grid_classic.tscn` (needs `grid`, `sequence`) |
| `set` | Array (any order, may be empty) | `set_scorer` | `keyset_stream.tscn` (keys = options) or `grid_classic.tscn` with `cells` |
| `choice` | one option id, or `"none"` to withhold | `choice_scorer` | `choice_card.tscn` |
| `go_nogo` | `"go"` or `"none"` | `go_nogo_scorer` | `keyset_stream.tscn` with `options: ["go"]`, param `single_press_ends: true` |
| `value` | a number; `response.tolerance` allowed | `value_scorer` | `choice_card.tscn` with numeric options |

## Presentations you can reuse

- **`presentations/choice_card.tscn`**: stimulus in the middle, option buttons below. Params: `columns`, `option_labels`, `option_colors` (a colour id such as `red`, or hex), `fast_feedback`, `commission_text` (the feedback chip after a response on a no-go trial; Stroop: "Grey: don't tap") and `example` (`{text, color, caption}`: a sample stimulus under the rules on the instructions pages). Supports a per-trial study phase when the stimulus has `study: [[a, b], ...]` and `study_ms`.
- **`presentations/keyset_stream.tscn`**: for streams; the input window stays open for `input.timeout_ms`, keys may be pressed in any combination. Params: `option_labels`, `single_press_ends`.
- **`presentations/spatial_span/grid_classic.tscn`**: n x n grid; `sequence` (one at a time) or `cells` (all at once). Param `theme`: `classic` or `constellation`. Second presentations are cheap: same scene, different `params`. Round 8 (16 Dec): a pressed square stays lit until the answer is done, a `sequence` square gets one small circle per press, and after a wrong answer the right squares light up together, numbered for a `sequence`.

A presentation must implement `is_accepting() -> bool` and `sim_respond(items: Array)` so the conformance test can drive it. The three above already do.

## Difficulty dimensions

`min` is the easiest value, `max` the hardest, `step` signed so that `min + k*step` walks toward `max`. Put the dimension that should move most often first in `order`, and repeat it to weight it (`["n", "isi_ms", "n", "streams"]`). For speed tasks the time limit is itself a dimension and the success rule is `correct_within_limit` with `rt_dimension` naming it.

Assessment: `ladder` for capacity tasks (levels are full difficulty vectors, non-decreasing in composite difficulty), `fixed_block` for speed and detection tasks (`ies` lower-better, `dprime` or `accuracy` higher-better). `sigma_ref` is a design guess of the typical session-to-session spread in raw-score units.

Plain wording (14 Dec, design/03): give every dimension a `label` a 10-year-old can read ("Time to answer", not "Response window") and its `unit`, `format` or `values`; give the assessment a `unit` so the result reads in an everyday unit ("about 4 squares in a row", "1.04 s per correct answer"). Player text may use `{steps}` for the `n` dimension. If the task's primary skill is new, add its texts to `data/skill_texts.json` and list it in a group there; the texts describe the skill and the game that checks it, and claim nothing about getting better. Changing an assessment so old results can't be compared (new levels on top) needs a new `assessment.edition`.

## Check list

```
python -I tools/validate_taskspec.py
<godot> --headless --path . --import                       # registers new class_name scripts
<godot> --headless --path . res://tests/task_conformance_test.tscn
<godot> --headless --path . res://tests/presentation_conformance_test.tscn
```
`<godot>` is `D:\Vineet\RnD\Godot_v4.6.3-stable_win64.exe\Godot_v4.6.3-stable_win64_console.exe`. Wrap runs in `timeout 300` (Git Bash) because a parse error in a test scene leaves Godot waiting forever. Read the log file for `SCRIPT ERROR` lines when a test hangs or fails.

## Testing only your tasks

Set `MG_TASKS` to a comma-separated list of task ids to restrict both conformance tests, for example in Git Bash:

```
MG_TASKS=flanker_search,choice_reaction timeout 300 <godot> --headless --path . res://tests/task_conformance_test.tscn
```

New generator and renderer scripts must NOT declare `class_name` (they are loaded by path), so no `--import` pass is needed and several people can test at once.

## Second presentation without a new scene

`choice_card` and `keyset_stream` accept `params.stimulus_overrides`, a Dictionary merged into every stimulus before rendering. A renderer can read such a field (for example `style: "fish"`) to draw differently, which gives a task a second presentation with no new scene.
