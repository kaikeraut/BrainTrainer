# 04 - Difficulty Engine, Assessment Method and Ability Index

Resolves GDD TODO 3, 4 and 5. Everything here is per task and per player, with no population data.

## 1. Difficulty vector

A task declares k difficulty dimensions in its TaskSpec. Each dimension has:

| Field | Meaning |
|---|---|
| `min` | the easiest value |
| `max` | the hardest value |
| `start` | value on a player's first ever run |
| `step` | signed increment; adding `step` always makes the trial harder, so `sign(step) == sign(max - min)` |

The current difficulty is the vector d = (d_1 ... d_k). Each dimension has a normalized level

    l_i = (d_i - min_i) / (max_i - min_i)        in [0, 1]

and the composite difficulty index is

    D = sum(w_i * l_i) / sum(w_i)                 in [0, 1]

with weights from `difficulty.weights` (default 1). D is used for logging, game score and the "reach" measure in section 6. Adaptation never operates on D; it operates on one dimension at a time.

## 2. Trial success

Each trial yields a boolean `success` from the spec's `measures.success` rule:

| rule | success when |
|---|---|
| `correct` | the response is fully correct |
| `correct_within_limit` | correct and `rt_ms <= d[rt_dimension]` (the time limit is itself a difficulty dimension) |
| `accuracy_at_least` | partial credit >= `value` (for sequence tasks with partial credit) |

## 3. Training staircase

### 3.1 Trial scope (default)

State per TaskRun: consecutive successes `c`, consecutive failures `f`, an undo stack `S` of dimensions that were made harder, a cycle pointer `p` into `difficulty.order`.

After each non-practice trial:

```
if success: c += 1; f = 0   else: f += 1; c = 0
if trial_index < min_trials_before_change: return
if c >= harder_after:
    dim = next dimension in order[] from p that is not at max   (p advances; wraps)
    if dim exists: d[dim] += step[dim]; push dim on S; emit difficulty_changed
    c = 0
elif f >= easier_after:
    dim = pop S if S not empty else order[0]
    if d[dim] != min[dim]: d[dim] -= step[dim]; emit difficulty_changed
    f = 0
```

Defaults `harder_after = 2`, `easier_after = 1` give the classic 1-up/2-down staircase, which converges where the player succeeds on about 71 percent of trials. Speed tasks use `harder_after = 3` (about 79 percent). `order` may repeat a dimension to weight it; for example `["span", "span", "isi_ms", "span", "grid"]` raises span three times as often as the others.

### 3.2 Round scope

For tasks where single trials are noisy (n-back, vigilance). After each round of n trials with accuracy a:

```
if a >= round_harder_accuracy (default 0.85): one harder step as above
elif a <= round_easier_accuracy (default 0.60): one easier step as above
else: no change
```

### 3.3 Persistence

At COMPLETION of a training run, d is stored as the task's difficulty state for the player (`difficulty_state` table). The next run starts from that state eased by one step on `order[0]` (see `02_task_anatomy.md` section 5).

## 4. Assessment

Assessment never adapts and never gives per-trial feedback. Two assessment types exist.

### 4.1 Ladder

For capacity tasks (span, n-back, rotation, matrix). The spec lists ordered levels L_1 ... L_m, each a full difficulty vector. For each level: run `trials_per_level` trials; the level is passed when `pass_count` trials succeed (or accuracy >= `pass_accuracy`). Stop after `stop_after_failed_levels` consecutive failed levels.

Raw score:

    s = index of highest passed level + (successes at the first failed level / trials_per_level)

Index starts at 0 for "no level passed". Higher is better. A player who passes all levels scores m. One run up the ladder is a **climb**.

Since 13 Dec the span, recall and matrix ladders use 2 trials per level (Spatial Span and Grid Recall pass at 1 of 2, the usual rule for span tests; Matrix Completion passes at 2 of 2) and Dual N-Back uses 14 trials per level, so a full climb fits in three parts (4.3).

### 4.2 Fixed block

For speed and detection tasks. One fixed difficulty vector, `trials` trials. Raw score per `assessment.score`:

| score | formula | direction |
|---|---|---|
| `accuracy` | correct / trials | higher better |
| `rt_median` | median RT of correct trials, ms | lower better |
| `ies` | median RT of correct trials / accuracy (inverse efficiency, ms) | lower better |
| `dprime` | z(hit rate) - z(false alarm rate), with log-linear correction: hr = (hits + 0.5)/(signals + 1), far = (false alarms + 0.5)/(noise + 1) | higher better |

Trials flagged `anticipation` are excluded from RT statistics and counted as errors.

### 4.3 Parts (decided 13 Dec)

Every baseline and every check-up is a **series of three parts of about one minute**. A part runs `max(4, round(60 / metadata.typical_trial_s))` scored trials. After each part the player picks "Next part now" or "Later". A part left for later opens the player's next training session, before the warm-up and outside the session clock.

- **Ladder.** The climb carries over from one part to the next. A climb that ends (a failed level, or the top level passed) also ends its part, and the next part starts a fresh climb from level 1. The series score is the mean of the finished climbs. A climb still open after part 3 was cut short, so its score is only a floor: it counts when it already reaches the mean of the finished climbs (it could only rise), or when no climb has finished.
- **Fixed block.** The score is computed over the trials of all three parts pooled. The spec's `trials` is the length of a single-sitting block and is used only by test tools.
- **Interrupted part.** It changes nothing: the series stays where it was.
- **Provisional.** After parts 1 and 2 the profile shows an index from the parts so far, marked provisional. The index is final after part 3.

### 4.4 Cadence

- Baseline: the first series of a task. Part 1 opens the next training session on its own for the three starting tasks (in manifest order: Spatial Span, Stroop Go/No-Go, Number Sprint) and for each task when it unlocks. One part per session, oldest series first.
- Check-up: after every 10 training sessions or 14 days, whichever comes first, offered on Home and the Assessments screen; it is started there, and its later parts open the next sessions. It can also be redone on demand.
- Familiarization: a player who has never run a task gets 2 unscored trials before part 1.

## 5. Ability index (self-referenced)

Population norms are cut, so every index compares the player with their own baseline.

### 5.1 Task-level

Let s_t be the raw score of assessment t of a task, with sign flipped where direction is lower-better so that higher is always better:

    s'_t = s_t              if higher_better
    s'_t = -s_t             if lower_better

Baseline mean:

    mu = s'_1   the score of the first finished series

Until 13 Dec the baseline was the mean of the first two assessments, because the first exposure carries a novelty penalty. A series now spreads that penalty over three short parts, usually in different sessions, so its score is the baseline.

Reference spread sigma_ref is a per-task constant from the spec (`assessment.sigma_ref`), expressed in raw-score units. It is a design estimate of the typical within-person session-to-session spread and is revisited in v2 once data exists.

Self-index:

    z_t = (s'_t - mu) / sigma_ref
    I_t = 100 + 15 * clamp(z_t, -3, 3)

I = 100 means "same as my baseline". Each 15 points is one reference spread. The scale is deliberately not called IQ anywhere in the product.

### 5.2 Skill-level

A skill may be assessed by several tasks. The skill index is the weighted mean of the latest task indices for tasks that tag the skill, with weight 1.0 for a primary target and 0.5 for a secondary target. A skill with no assessed task has no index and is shown as "not yet assessed", never as 100.

### 5.3 Trend

Trend per skill is the least-squares slope of I over the last 5 assessments, reported in index points per week. Fewer than 3 points: no trend shown.

### 5.4 Cognitive profile

The profile is the vector of skill indices and trends over the v1 skills, plus the reach measure below. It is recomputed after every assessment and stored in `ability` rows; the profile screen reads only those rows.

## 6. Reach (absolute, cross-skill)

Self-indices cannot be compared across skills. For a within-product absolute view, each task also reports

    reach = D of the stored training difficulty state   in [0, 1]

that is, how far into the task's difficulty space the player trains. Reach per skill is the max over its primary tasks. The profile screen labels the three highest-reach skills "strongest here" and the three lowest "most room", and the three highest trends "most improved". These are the only strength and weakness statements v1 makes.

## 7. Game score, kept apart

Training trials earn points:

    points = base_points * (1 + D) * credit * streak_multiplier

where credit is 1, partial credit, or 0, and the streak multiplier rises by 0.1 per consecutive success up to 2.0. XP is the sum of points. Assessment trials earn nothing. XP, levels, streaks and unlocks are stored in `progression` and are never read by the ability or profile code. This is the mechanical guarantee behind the frozen principle "game performance is not cognitive ability".

## 8. Worked example: Spatial Span

Dimensions: span (2 to 12, start 3, step +1), isi_ms (1000 to 400, start 800, step -100), grid (3 to 5, start 3, step +1). Order `["span", "span", "isi_ms", "span", "grid"]`. Trial scope, `harder_after = 2`, `easier_after = 1`.

Training, first run: d = (3, 800, 3), D = (0.1 + 0.33 + 0) / 3 = 0.14.
Trials 1 and 2 succeed: span -> 4, S = [span]. Trials 3 and 4 succeed: span -> 5, S = [span, span]. Trial 5 fails: pop span -> 4. Trials 6 and 7 succeed: pointer is at isi_ms -> 700, S = [span, isi_ms]. The run ends at (4, 700, 3); stored. Next run starts at (3, 700, 3).

Assessment ladder: levels span 3, 4, 5, 6, 7, 8, 9, 10 at isi 800 and grid 3 (grid 4 from span 7). Two trials per level, pass at 1. A part is round(60 / 8) = 8 trials. Baseline series: climb 1 passes levels 1 to 4 (span 6) and fails both trials at span 7, so it scores 4 and ends in part 2; climb 2 also scores 4; climb 3 in part 3 passes span 7 and fails span 8, scoring 5. s = (4 + 4 + 5) / 3 = 4.33 = mu. sigma_ref = 0.8 levels. A check-up two weeks later scores 5.67: z = (5.67 - 4.33) / 0.8 = 1.68, I = 125.
