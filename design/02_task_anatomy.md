# 02 - Task Anatomy and Runtime Model

Resolves GDD TODO 1. Defines the fixed life cycle every task follows, the runtime hierarchy, the engine components and the events they emit. Every v1 task, and every later task, runs through this model unchanged; tasks differ only in their TaskSpec (see `03_taskspec_schema.md`).

## 1. Runtime hierarchy

```
Session            user-selected duration, one check-in, warm-up / core / challenge / cool-down
  TaskRun          one task in one mode (training or assessment) with one presentation
    Round          a block of trials; difficulty may change between or within rounds
      Trial        one stimulus, one response, one measurement
```

| Level | Owner | Created by | Ends when |
|---|---|---|---|
| Session | SessionPlanner | user pressing Start | planned duration reached or user stops |
| TaskRun | TaskRunner | SessionPlanner (or Assessment menu) | trial budget met, assessment stop rule fired, or user aborts |
| Round | TaskRunner | TaskRunner | `trials_per_round` trials done |
| Trial | TaskRunner | TaskRunner | feedback stage ends |

## 2. The eight stages

The anatomy is fixed: **start, instructions, stimulus, interaction, response, measurement, feedback, completion**. Three stages belong to the TaskRun, five form the trial loop.

```
TaskRun:   START -> INSTRUCTIONS -> [PRACTICE] -> ( trial loop ) -> COMPLETION
Trial:     STIMULUS -> INTERACTION -> RESPONSE -> MEASUREMENT -> FEEDBACK -> [ADAPT] -> next trial
```

| Stage | What happens | Owner | Data produced |
|---|---|---|---|
| START | Load TaskSpec, choose presentation, resolve starting difficulty vector (section 5), seed the stimulus generator, open the TaskRun record | TaskRunner | `task_run` row (started) |
| INSTRUCTIONS | Show instructions. Full text on the player's first run of this task; a one-line reminder afterwards. Player confirms to continue | Presentation | none |
| PRACTICE | Training mode only, first run only, or on request. 3 practice trials at the spec start difficulty. Logged with `practice = true`, never adapt, never score | TaskRunner | `trial` rows flagged practice |
| STIMULUS | Generator builds the stimulus from the difficulty vector and a per-trial seed. Presentation renders it. `stimulus_onset` is the first frame it is visible | Generator, Presentation | stimulus seed, onset timestamp |
| INTERACTION | Input window opens at onset plus `input.open_after_ms`. Presentation captures raw input events until a response is complete or `input.timeout_ms` elapses | InputAdapter | raw input events |
| RESPONSE | Raw input is reduced to one response object (a sequence, a choice, a go or no-go, a value). Optional confidence prompt if the overlay is on | InputAdapter | response object, confidence |
| MEASUREMENT | Scorer compares response with the expected answer: correctness, partial credit, RT, error type, trial success per the spec's success rule | Scorer | `trial` row |
| FEEDBACK | Per mode and spec: immediate correctness, the correct answer, nothing. Assessment shows nothing per trial | FeedbackController, Presentation | feedback flag |
| ADAPT | Training only. DifficultyEngine applies the staircase (see `04_difficulty_and_assessment.md`) and returns the next difficulty vector | DifficultyEngine | difficulty for next trial |
| COMPLETION | Summarize the run, write task performance, update difficulty state (training) or produce an assessment score (assessment), hand control back to SessionPlanner | TaskRunner | `task_run` row (ended), `assessment` row if assessment |

## 3. Mode differences

| Aspect | Training | Assessment |
|---|---|---|
| Difficulty | Adaptive per trial or per round | Fixed ladder or fixed block, never adapts |
| Feedback per trial | Per spec, usually immediate | None. Summary only at completion |
| Practice trials | First run or on request | Never, except a 2-trial familiarization if the player has never run the task |
| Confidence overlay | One random trial per round, every task (13 Dec) | Never (13 Dec) |
| Game score and XP | Earned | Never earned. Assessment is not a game |
| Trial budget | `training.rounds * training.trials_per_round` | Three parts of about a minute each (design/04 section 4.3) |
| Abort | Allowed, run marked aborted, difficulty state kept | Allowed, run marked aborted, no score written |

## 4. Engine components

| Component | Responsibility | Must not |
|---|---|---|
| SessionPlanner | Picks tasks and modes to fill the chosen duration; orders warm-up, core, challenge, cool-down | Touch trial data |
| TaskRunner | Owns the state machine above for one TaskRun | Know anything about rendering |
| StimulusGenerator | One class per `generator.type`; deterministic from (difficulty, seed) | Hold state across trials beyond the seed |
| Presentation | A Godot scene implementing the Presentation contract (section 6). Renders stimulus, captures input, shows feedback | Score, adapt, or read the expected answer before RESPONSE |
| InputAdapter | Maps device input (mouse, touch, keyboard, gamepad) to a response object | Interpret correctness |
| Scorer | One class per `response.type`; pure function (expected, response, timing) -> measurement | Depend on presentation |
| DifficultyEngine | Staircase per dimension; starting difficulty; difficulty state persistence | Run in assessment |
| AssessmentEngine | Ladder and fixed-block execution, stop rules, raw score, ability index | Adapt |
| FeedbackController | Decides what to show after a trial and at completion from mode and spec | Change scoring |
| TrialLogger | Writes every trial, run and session to SQLite (see `05_data_schema.md`) | Drop practice or aborted data |
| PlayerProfile | Ability profile, skill history, difficulty state, strengths and weaknesses | Mix game score into ability |

## 5. Starting difficulty

- First ever training run of a task: the spec's `start` value on every dimension.
- Later training runs: the stored difficulty state for that task, with the lead dimension eased by one step so the run begins slightly below the last level reached.
- Assessment: the ladder's first level, or the fixed block's difficulty, always.
- Warm-up slot in a session: two steps below stored state on the lead dimension; cool-down slot: stored state minus one step with feedback on.
- Replay from the Games list (13 Dec, session mode `free_play`): stored state minus one step, like a core slot. Rounds continue one at a time until the player picks Done; each finished round stores its difficulty.

## 6. Presentation contract

A presentation is a Godot scene with a script that implements:

```
setup(spec: TaskSpec, presentation_params: Dictionary)   # once per TaskRun
present(stimulus: Dictionary, difficulty: Dictionary)     # STIMULUS stage; must emit stimulus_shown on first visible frame
open_input(window: Dictionary)                            # INTERACTION; emits response_complete(raw) or input_timeout
show_feedback(result: Dictionary, mode: String)           # FEEDBACK
show_completion(summary: Dictionary)                      # COMPLETION
teardown()
```

Shared pages come from `PresentationBase`: instructions (with an optional `instruction_extra()` example under the rules; Stroop shows a grey sample word, 13 Dec), between rounds, task complete, `show_part_done(info) -> bool` (Next part now or Later) and `show_replay_round(info) -> bool` (13 Dec: after each round of a replay, Another round or Done).

Since 14 Dec (user decision) these pages use the plain words of `03_taskspec_schema.md`: the page between rounds and the end of a training run ("Game complete") carry the difficulty card of `04_difficulty_and_assessment.md` section 3.4; the end of an assessment says "Assessment complete" with the result against the starting point; tiles read right, typical answer (seconds) and points. During training the session shows the Difficulty bar under the answer dots; titles read "Game 2 of 3" (with "Round 1 of 2" only when a game has more than one round) and "Assessment · part 1 of 3".

Back during play (13 Dec): the session calls `TaskRunner.hold()` while its "End session?" sheet is open and `release()` on Keep playing (End session aborts, as X does). `hold()` calls the presentation's `cancel_trial()`, which ends a pending answer or confidence question at once and clears the stimulus; steps of the dropped trial stop at their next pause. A trial dropped before its answer is stored leaves no row, and after Keep playing a new item (new seed) takes the same trial index. A trial already stored when back came still counts. A page between trials (instructions, round page) just waits under the sheet. Leaving the app during a game (Home, app switch, screen off, a call, the notification shade) holds the runner the same way: the session opens the sheet just after Android's pause or focus-loss notification (Godot cannot add the sheet while a notification goes through the tree), and coming back finds it open.

Rules: a presentation receives the stimulus but never the expected answer until `show_feedback`. A task with two presentations must produce identical `trial` rows for identical seeds and inputs; this is the test that proves the task-versus-mechanic split.

## 7. Timing rules

- Reaction time is measured from `stimulus_onset`, which is the first rendered frame, not the call to `present`. Presentations emit `stimulus_shown` from the frame callback.
- Timestamps use the engine's microsecond clock. Frame delta at onset is stored so RT can be corrected for frame quantization.
- A response faster than `measures.anticipation_ms` (default 150 ms) is logged with `error_type = anticipation` and counted as incorrect.
- No response before `input.timeout_ms` is logged as `error_type = omission`.
- Input is ignored between trials for `inter_trial_ms` to avoid carry-over presses.

## 8. Events

Emitted by TaskRunner in order. TrialLogger, FeedbackController and the UI subscribe; nothing else calls them directly.

```
task_run_started(run_id, task_id, mode, presentation_id, difficulty)
round_started(run_id, round_index, difficulty)
trial_started(run_id, trial_index, difficulty, seed)
stimulus_shown(run_id, trial_index, onset_us, frame_delta_us)
response_received(run_id, trial_index, response, rt_ms, confidence)
trial_scored(run_id, trial_index, measurement)
feedback_shown(run_id, trial_index, feedback_kind)
difficulty_changed(run_id, trial_index, dimension, old, new, reason)
round_ended(run_id, round_index, round_summary)
task_run_ended(run_id, summary, aborted)
practice_turn(run_id, n, total)             # round 8: the top line says "Practice 3 of 6"
new_look_shown(run_id, trial_index, look)   # round 8: before the item, see below
```

Round 8 (15 Dec, user decisions):

- **Practice.** A person's first training game of a task (no saved difficulty yet, even after an assessment of it) starts with the spec's `practice_trials`; practice never moves the level or counts for points.
- **Time to settle.** When a step changes a dimension that has `new_look` words (design/03), the runner emits `new_look_shown` and awaits `presentation.show_new_look(stimulus, look)` before the next item: the new buttons, key, row or grid with a line naming the change, for `NEW_LOOK_S` (1.5 s). The engine then holds the level for 3 answers (`SETTLE_ANSWERS`).
- **How-to-play cards.** `show_instructions` first shows the task's 4 cards (`ui/howto/howto_cards.gd`, words in `data/howto_cards.json`) when the person has not seen them, then the rules with a "How to play" button that shows them again with Skip.
- **Leaving early.** The runner counts `answered` (practice included). A run aborted with nothing answered writes no `task_run` row; a session with nothing answered goes back to the page it was started from and counts nothing.
- **Catch games** (`measures.catch`, design/03): each turn stores targets, caught and false_taps; the round and run scores are (caught - false_taps) / targets, never below 0. A turn with nothing to tap and no tap is outcome "none": no dot, no points, no confidence question.

## 9. Error types

Common vocabulary used by every scorer. A task uses the subset its `measures.error_types` lists.

| Error type | Meaning |
|---|---|
| omission | No response in the window |
| commission | Response when none was expected (no-go, non-target) |
| wrong_choice | Wrong alternative selected |
| order | Right items, wrong order |
| intrusion | Item not in the stimulus was reported |
| anticipation | Response before the anticipation threshold |
| timeout_partial | Sequence or multi-part response not completed in time |
