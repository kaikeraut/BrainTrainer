# 03 - TaskSpec Schema

Resolves GDD TODO 2. The machine-readable schema is `schema/taskspec.schema.json`; this page explains each block and the rules the validator (`tools/validate_taskspec.py`) enforces beyond the schema. A TaskSpec is a JSON file in `tasks/`, loaded by the engine at start-up and cached in `task_spec_cache` with its version.

The blocks map one-to-one onto GDD Foundation 6.

| Block | Foundation 6 item | Content |
|---|---|---|
| `id`, `version`, `name`, `description` | 6.1 Task identity | Stable snake_case id; version increments on any change that affects scoring or difficulty |
| `instructions`, `reminder` (optional) | 6.1 Task identity | What the player reads: up to five short rules shown on the first three plays, then the one-line `reminder` (also shown above the stimulus). `description` stays the designer's text. Wording only: no version bump. A `{steps}` placeholder reads the `n` dimension, as in Dual N-Back's "the square 2 steps back" (14 Dec) |
| `targets`, `pattern` | 6.2 Cognitive targets | Canonical skill IDs from `data/skills.json` (primary weight 1.0, secondary 0.5) and one Foundation 5 pattern |
| `generator`, `presentations` | 6.3 Game mechanic | The stimulus generator type and params; the list of Godot presentation scenes that can render it |
| `difficulty` | 6.4 Difficulty parameters | Dimensions with easiest `min`, hardest `max`, `start`, signed `step`; adaptation `order` (repeats allowed); optional `weights`. Since 14 Dec each dimension also has the plain `label` players read ("Time to answer") and optionally `unit` (`ms`, `deg`), `format` or `values` (section below) |
| `stimulus`, `input` | 6.5 Input / interaction | Modalities, exposure, input device type, timeout, window opening |
| `response` | 6.6 Output / expected response | Response type and scoring function |
| `measures` | 6.7 Performance measures | Primary measure, secondary measures, allowed error types, success rule, anticipation threshold |
| `training` | 6.8 Training configuration | Rounds, trials, practice, adaptation rule, feedback, confidence overlay |
| `assessment` | 6.9 Assessment configuration | Either a `ladder` or a `fixed_block`, with score type, direction and `sigma_ref`. Since 14 Dec a `unit` says how players read the result, and an optional `edition` names a new edition of the assessment (section below) |
| `age_bands` (optional) | 10.8 Age adaptation (13 Dec, user decision) | Bands by age, each with `id`, `min_age`, `max_age` and optional changes: `dimensions` (a dimension's `min`, `max`, `start`), `generator_params`, `typical_trial_s`, and `assessment` (`difficulty`, `sigma_ref`). Exactly one band is `default`: the spec as written, used when no age is known; assessment rows from before bands belong to it. The engine serves the copy for the age of the person playing (`Tasks.set_age`, `TaskSpec.with_band`); the id stays, so progress stays per task, and a new band starts a new baseline. Only Number Sprint has bands so far |
| `metadata` | 6.10 Task metadata | Timing for the SessionPlanner, tags, paradigm reference, unlock rule: `"unlock": {"level": N}`, the player level that opens the task (13 Dec; three tasks at level 1, then one per level) |

## Value references

Some timing fields accept a reference instead of a number:

- `"difficulty:<dimension>"` reads the current value of a difficulty dimension (for example a response window that is itself adapted).
- `"per_item:<ms>"` multiplies by the number of items in the stimulus (sequence tasks).

## Plain wording (14 Dec, user decision)

What a player reads comes from the spec, so every game speaks the same plain words (`engine/plain_units.gd`).

**Settings.** Each difficulty dimension has a `label`, the name on screen ("Time to answer", "Squares to remember"); 42 dimensions in 14 tasks. The value reads by `unit` (`ms` shows seconds, `deg` degrees) or by one of:

| Field | Reads as | Used by |
|---|---|---|
| `format: share10` | "6 in 10" (values in tenths) | Stroop's two word shares, Flanker, Rule Switch, Dual Task, Vigilance's look-alike letters |
| `format: share20` | "3 in 20" (values in twentieths) | Vigilance Stream's targets |
| `format: grid` | "3×3" | Spatial Span, Grid Recall |
| `values` | one word per step from `min` to `max` | Number Sprint's sums ("+ only", "+ and −", "+, − and ×"), Matrix Completion's look-alike answers, Dual N-Back's things to track |

**Assessment result.** `assessment.unit` says how the result reads on Profile, Reports and the end of an assessment, always next to the player's own starting point:

| `kind` | Result | Example (`name`, `phrase`) |
|---|---|---|
| `ladder_dim` | the `dimension` of the levels passed, with `did`, the verb for one try | Spatial Span: "about 4 squares in a row" (`squares`, `squares in a row`, did `repeated`); also Grid Recall, Pair Association, Dual N-Back |
| `ladder_level` | the level passed, out of the number of levels | Mental Rotation, Matrix Completion: "level 6 of 8" |
| `seconds` | the score in seconds (`rt_median`, `ies`) | Stroop: "1.04 s per correct answer"; Choice Reaction: "per answer" |
| `percent_right` | accuracy | Dual Task: "% right" |
| `points` | the index itself, on the game's own scale with the start at 100 | Vigilance Stream (`dprime` has no everyday unit) |

`describe` is the one line under the chart heading on Reports ("Squares you can repeat in a row.").

**Edition.** `assessment.edition` names a new edition of an assessment. It shares the `band` field of assessment rows with age bands, so a task has one or the other. Rows from an earlier edition stop counting: the next series sets a new starting point, and Reports keeps the old one greyed. Mental Rotation's edition `8-levels` (spec version 2) added levels 7 and 8, because a first starting point at the top level, 6 of 6, could never show a change.

**Skill texts.** `data/skill_texts.json` holds the approved texts of every skill a game measures directly (primary target): `name`, `one_line` (also on Profile), `what`, `why`, five `where` items and `in_avadhan`, plus the Profile `groups`. The texts make no claim that playing improves anything.

## Round 8 fields (15 Dec, user decisions)

- `measures.catch` `{label}`: a catch game (Dual N-Back, Dual Task, Vigilance Stream). Only what should be tapped counts: each turn stores targets, caught and false_taps, and the score is (caught - false_taps) / targets, never below 0. `label` names the tile on the round page ("matches caught", "right taps", "X's caught"). An assessment `score` may be `catch`.
- `assessment.edition_change`: one plain line shown where an old starting point stops counting, for example "the assessment started counting only what you should tap".
- `difficulty.dimensions.<k>.new_look` `{up, down}`: the dimension changes what is on screen, so a step shows the new look on its own first, with these words ("New colour: {added}", "Bigger grid: {n} by {n}"); design/04 section 3.1a. The shared word shapes are `$defs.lookWords` in the schema.
- Format `row` (Flanker): the value counts the side arrows; players read the whole row, the value plus the middle arrow ("3 arrows").

## Validator rules beyond the schema

1. Every id in `targets` exists in `data/skills.json`, is a leaf, and has status in {v1, v1-measure, v1-overlay, v2, v3}. Alias and group ids are rejected.
2. Every name in `difficulty.order`, `difficulty.weights`, `success.rt_dimension`, every ladder level key, and the fixed-block difficulty keys exists in `difficulty.dimensions`.
3. For each dimension: `start` lies between `min` and `max`, `min != max`, and `sign(step) == sign(max - min)`.
4. Ladder levels are complete vectors (every dimension present) and strictly non-decreasing in composite difficulty D.
5. `pass_count <= trials_per_level`; exactly one of `pass_count` or `pass_accuracy` is given.
6. `success.rule == correct_within_limit` requires `rt_dimension`; `accuracy_at_least` requires `value`.
7. `adaptation.scope == trial` requires `harder_after` and `easier_after`; `round` requires both accuracy thresholds with easier < harder.
8. Exactly one presentation has `default: true`.
9. `pattern` is one of 5.1 to 5.16.
10. `age_bands` (13 Dec): exactly one band is `default` and it changes nothing; band ids are unique; ages neither overlap nor leave a gap; each band's dimensions, merged with the spec's, pass rule 3; its generator params exist in `generator.params`; its `assessment.difficulty` needs a `fixed_block`, names every dimension and lies inside the band's limits. A dimension with `values` may change only its `max` and `start` in a band (14 Dec).
11. Plain wording (14 Dec): every dimension has a `label`. `share10` and `share20` values lie between 0 and 1 in whole tenths or twentieths; `grid` needs an int dimension; `values` needs an int dimension and one word per step; a dimension has `format` or `values`, not both.
12. Assessment unit (14 Dec): a ladder uses `ladder_dim` or `ladder_level`; a fixed block's kind follows its score (`rt_median` and `ies` seconds, `accuracy` percent_right, `dprime` points). Only `ladder_dim` has `did` and `dimension`; that dimension appears in every level, never falls from one level to the next and changes between levels 1 and 2.
13. `assessment.edition` and `age_bands` are not used together (14 Dec).
14. Player text (14 Dec): `{steps}` needs an `n` dimension; no other placeholder is allowed.
15. Skill texts (14 Dec): every primary target of every task has texts in `data/skill_texts.json` with every part filled and five `where` items; no skill has texts without a game that measures it; the groups list every skill exactly once.
16. Time to settle (round 8, 15 Dec): `new_look` needs an int dimension. Its `up` and `down` words are a string, or a list with one entry per step from `min` to `max` (the step that can't be reached going that way stays empty). Placeholders are `{n}` (the new value), `{added}` and `{symbol}`. A `row` format needs an int dimension.
17. Catch games (round 8): `measures.catch` only on games with keys to tap (`response.type` `set` or `go_nogo`); an assessment `score` of `catch` needs `measures.catch` and reads as `percent_right`. `assessment.edition_change` (the player's line on why a starting point is measured again) needs an `edition`.

## Minimal example

See `tasks/spatial_span.json` (ladder, sequence response), `tasks/dual_nback.json` (round-scope adaptation, keyset response) and `tasks/stroop_gonogo.json` (fixed-block assessment, speed success rule). The three cover every assessment type, every adaptation scope and three of the five response types.
