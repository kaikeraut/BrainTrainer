# 03 - TaskSpec Schema

Resolves GDD TODO 2. The machine-readable schema is `schema/taskspec.schema.json`; this page explains each block and the rules the validator (`tools/validate_taskspec.py`) enforces beyond the schema. A TaskSpec is a JSON file in `tasks/`, loaded by the engine at start-up and cached in `task_spec_cache` with its version.

The blocks map one-to-one onto GDD Foundation 6.

| Block | Foundation 6 item | Content |
|---|---|---|
| `id`, `version`, `name`, `description` | 6.1 Task identity | Stable snake_case id; version increments on any change that affects scoring or difficulty |
| `instructions`, `reminder` (optional) | 6.1 Task identity | What the player reads: up to five short rules shown on the first three plays, then the one-line `reminder` (also shown above the stimulus). `description` stays the designer's text. Wording only: no version bump |
| `targets`, `pattern` | 6.2 Cognitive targets | Canonical skill IDs from `data/skills.json` (primary weight 1.0, secondary 0.5) and one Foundation 5 pattern |
| `generator`, `presentations` | 6.3 Game mechanic | The stimulus generator type and params; the list of Godot presentation scenes that can render it |
| `difficulty` | 6.4 Difficulty parameters | Dimensions with easiest `min`, hardest `max`, `start`, signed `step`; adaptation `order` (repeats allowed); optional `weights` |
| `stimulus`, `input` | 6.5 Input / interaction | Modalities, exposure, input device type, timeout, window opening |
| `response` | 6.6 Output / expected response | Response type and scoring function |
| `measures` | 6.7 Performance measures | Primary measure, secondary measures, allowed error types, success rule, anticipation threshold |
| `training` | 6.8 Training configuration | Rounds, trials, practice, adaptation rule, feedback, confidence overlay |
| `assessment` | 6.9 Assessment configuration | Either a `ladder` or a `fixed_block`, with score type, direction and `sigma_ref` |
| `age_bands` (optional) | 10.8 Age adaptation (13 Dec, user decision) | Bands by age, each with `id`, `min_age`, `max_age` and optional changes: `dimensions` (a dimension's `min`, `max`, `start`), `generator_params`, `typical_trial_s`, and `assessment` (`difficulty`, `sigma_ref`). Exactly one band is `default`: the spec as written, used when no age is known; assessment rows from before bands belong to it. The engine serves the copy for the age of the person playing (`Tasks.set_age`, `TaskSpec.with_band`); the id stays, so progress stays per task, and a new band starts a new baseline. Only Number Sprint has bands so far |
| `metadata` | 6.10 Task metadata | Timing for the SessionPlanner, tags, paradigm reference, unlock rule: `"unlock": {"level": N}`, the player level that opens the task (13 Dec; three tasks at level 1, then one per level) |

## Value references

Some timing fields accept a reference instead of a number:

- `"difficulty:<dimension>"` reads the current value of a difficulty dimension (for example a response window that is itself adapted).
- `"per_item:<ms>"` multiplies by the number of items in the stimulus (sequence tasks).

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
10. `age_bands` (13 Dec): exactly one band is `default` and it changes nothing; band ids are unique; ages neither overlap nor leave a gap; each band's dimensions, merged with the spec's, pass rule 3; its generator params exist in `generator.params`; its `assessment.difficulty` needs a `fixed_block`, names every dimension and lies inside the band's limits.

## Minimal example

See `tasks/spatial_span.json` (ladder, sequence response), `tasks/dual_nback.json` (round-scope adaptation, keyset response) and `tasks/stroop_gonogo.json` (fixed-block assessment, speed success rule). The three cover every assessment type, every adaptation scope and three of the five response types.
