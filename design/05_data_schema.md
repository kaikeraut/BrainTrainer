# 05 - Data Schema (SQLite, local)

Resolves GDD TODO 9. One SQLite file per player profile, stored under Godot's `user://` directory. All JSON columns hold UTF-8 JSON text. Timestamps are ISO-8601 UTC strings; durations and reaction times are integers in milliseconds unless the column name says otherwise.

## Design rules

- Every trial is stored, including practice and aborted runs, with flags. Nothing is aggregated away at write time; reports are computed from trial rows.
- Ability data (`assessment`, `ability`) is written only by AssessmentEngine. Progression data (`progression`) is written only by the game layer. No table holds both.
- TaskSpecs are versioned; every run records the spec version it ran under so old data stays interpretable.
- Personal data is kept to a first name and an age in years, both local (13 Dec, user decision: people on one phone). No email, birth date or device identifier.

## Tables

```sql
CREATE TABLE player (
  id            TEXT PRIMARY KEY,          -- uuid
  created_at    TEXT NOT NULL,
  display_name  TEXT,                      -- optional, local only
  settings_json TEXT NOT NULL DEFAULT '{}' -- accessibility, preferences (F7.7, F12)
);

CREATE TABLE task_spec_cache (
  task_id       TEXT NOT NULL,
  version       INTEGER NOT NULL,
  spec_json     TEXT NOT NULL,
  PRIMARY KEY (task_id, version)
);

CREATE TABLE session (
  id                 TEXT PRIMARY KEY,
  player_id          TEXT NOT NULL REFERENCES player(id),
  started_at         TEXT NOT NULL,
  ended_at           TEXT,
  planned_duration_s INTEGER NOT NULL,     -- user-selected (F4.2)
  kind               TEXT NOT NULL,        -- 'training' | 'assessment' | 'mixed' | 'free_play' (a replay from Games: no check-in, not counted as a session)
  alertness          INTEGER,              -- 1..3 check-in (9.1), context only
  mood               INTEGER,              -- 1..3 check-in (4.7), context only
  plan_json          TEXT NOT NULL,        -- slots: warm_up / core / challenge / cool_down with task ids
  summary_json       TEXT,                 -- filled at end (F4.7)
  aborted            INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE task_run (
  id                    TEXT PRIMARY KEY,
  session_id            TEXT REFERENCES session(id),   -- NULL for a standalone assessment
  player_id             TEXT NOT NULL REFERENCES player(id),
  task_id               TEXT NOT NULL,
  spec_version          INTEGER NOT NULL,
  mode                  TEXT NOT NULL,     -- 'training' | 'assessment'
  slot                  TEXT,              -- 'warm_up' | 'core' | 'challenge' | 'cool_down' | 'free_play' | NULL
  presentation_id       TEXT NOT NULL,
  started_at            TEXT NOT NULL,
  ended_at              TEXT,
  start_difficulty_json TEXT NOT NULL,
  end_difficulty_json   TEXT,
  rng_seed              INTEGER NOT NULL,
  summary_json          TEXT,              -- accuracy, median rt, trials, points earned (training)
  aborted               INTEGER NOT NULL DEFAULT 0,
  active_s              REAL,              -- 14 Dec: seconds on screen answering; instructions, round pages and pauses are not counted. Reports' minutes. Missing on older rows: they count from the first answer to the last
  kept                  INTEGER,           -- 14 Dec: 1 when Profile kept this run's difficulty (a training run that ended normally, or a replay with a finished round); 0 otherwise, including assessments
  kept_reach            REAL               -- 14 Dec: composite D of the kept vector, -1 when nothing was kept; Reports' difficulty chart
);
-- Round 8 (15 Dec): a run left before its first answer (practice included) writes no task_run row and
-- no trial rows, so it is in no chart and no "Games played" list. summary_json carries `answered`
-- (items answered, practice included) and, for a catch game, `catch` {targets, caught, false_taps}.

CREATE TABLE trial (
  id               INTEGER PRIMARY KEY AUTOINCREMENT,
  task_run_id      TEXT NOT NULL REFERENCES task_run(id),
  trial_index      INTEGER NOT NULL,     -- contiguous: an item dropped by back during play (13 Dec) has no row; its replacement takes the index
  round_index      INTEGER NOT NULL,
  practice         INTEGER NOT NULL DEFAULT 0,
  difficulty_json  TEXT NOT NULL,          -- vector in force for this trial
  difficulty_index REAL NOT NULL,          -- composite D
  seed             INTEGER NOT NULL,       -- stimulus is reproducible from (spec, difficulty, seed)
  expected_json    TEXT NOT NULL,
  response_json    TEXT,
  correct          INTEGER NOT NULL,       -- 0/1
  credit           REAL NOT NULL,          -- 0..1 partial credit
  success          INTEGER NOT NULL,       -- per measures.success rule
  rt_ms            INTEGER,                -- NULL on omission
  onset_frame_delta_us INTEGER,
  error_type       TEXT,                   -- see 02_task_anatomy.md section 9
  confidence       INTEGER,                -- 1..3 overlay, NULL if off
  feedback_kind    TEXT,                   -- 'none' | 'correctness' | 'correct_answer'
  targets          INTEGER,                -- round 8, catch games only (Dual N-Back, Dual Task, Vigilance Stream): things to tap this turn
  caught           INTEGER,                -- of those, tapped
  false_taps       INTEGER,                -- taps on anything else, or too early
  ts               TEXT NOT NULL
);
CREATE INDEX trial_run_idx ON trial(task_run_id, trial_index);

CREATE TABLE difficulty_state (                -- F7.5 difficulty history (current)
  player_id   TEXT NOT NULL REFERENCES player(id),
  task_id     TEXT NOT NULL,
  state_json  TEXT NOT NULL,                 -- last difficulty vector
  reach       REAL NOT NULL,                 -- composite D of state_json
  updated_at  TEXT NOT NULL,
  PRIMARY KEY (player_id, task_id)
);

CREATE TABLE assessment (                      -- F3.2, F11.5
  id            TEXT PRIMARY KEY,
  player_id     TEXT NOT NULL REFERENCES player(id),
  task_id       TEXT NOT NULL,
  task_run_id   TEXT NOT NULL REFERENCES task_run(id),
  spec_version  INTEGER NOT NULL,
  score_type    TEXT NOT NULL,               -- 'ladder_level' | 'ies' | 'accuracy' | 'dprime' | 'rt_median'
  raw_score     REAL NOT NULL,
  direction     TEXT NOT NULL,               -- 'higher_better' | 'lower_better'
  is_baseline   INTEGER NOT NULL DEFAULT 0,
  band          TEXT,                        -- 13 Dec: the age band (Number Sprint); 14 Dec: or the assessment edition (Mental Rotation '8-levels'). Rows of another band or an earlier edition no longer count for the starting point
  ts            TEXT NOT NULL
);

CREATE TABLE ability (                         -- F7.2, F3.5
  id            INTEGER PRIMARY KEY AUTOINCREMENT,
  player_id     TEXT NOT NULL REFERENCES player(id),
  skill_id      TEXT NOT NULL,               -- canonical GDD id
  task_id       TEXT,                        -- NULL for a skill-level row
  assessment_id TEXT REFERENCES assessment(id),
  z             REAL NOT NULL,
  self_index    REAL NOT NULL,               -- 100 + 15 z, clamped
  provisional   INTEGER NOT NULL DEFAULT 0,  -- stored rows are final; a 3-part series in progress lives in the profile state (assessment_series) and is shown provisional
  ts            TEXT NOT NULL
);

CREATE TABLE progression (                     -- F8, F9: game layer only
  player_id        TEXT PRIMARY KEY REFERENCES player(id),
  xp               INTEGER NOT NULL DEFAULT 0,
  level            INTEGER NOT NULL DEFAULT 1,
  streak_days      INTEGER NOT NULL DEFAULT 0,
  last_session_day TEXT,
  unlocks_json     TEXT NOT NULL DEFAULT '[]',
  achievements_json TEXT NOT NULL DEFAULT '[]'
);

CREATE TABLE event_log (                       -- optional diagnostics, pruned to last 30 days
  id    INTEGER PRIMARY KEY AUTOINCREMENT,
  ts    TEXT NOT NULL,
  kind  TEXT NOT NULL,
  payload_json TEXT
);

CREATE TABLE meta (
  key   TEXT PRIMARY KEY,
  value TEXT NOT NULL                        -- schema_version, app_version, created_at
);
```

## Derived views (computed in code, listed for the analytics design)

| Report (F11) | Source | Computation |
|---|---|---|
| Task performance 11.3 | trial | per run: accuracy, median RT, RT IQR, error-type counts |
| Skill data 11.4 | ability | latest self_index and trend per skill |
| Trend 11.6 | assessment, ability | slope of self_index over last 5 assessments |
| Error analysis 11.7 | trial | error_type distribution by difficulty level |
| Training effectiveness 11.9 | trial, difficulty_state | reach over time; sessions to each reach milestone |
| Learning curve (2.x) | trial | success rate against cumulative trials, per task |
| Calibration (10.3) | trial | accuracy at each confidence level; Brier-style gap. Shown since 14 Dec as plain sentences with counts, each level only from 10 answers |
| Minutes trained (14 Dec) | task_run, trial | per day for the last 7 days, or per week: the sum of `active_s` over every run, assessments and replays included; rows without it count from their first answer to their last |
| Difficulty reached per game (14 Dec) | task_run | `kept_reach` of each run that kept its difficulty, with its date |
| Assessments per game (14 Dec) | assessment | that game's own rows in its current band or edition, in the game's unit, against its own starting point; rows of an earlier band or edition drawn greyed |
| Mistakes in words (14 Dec) | trial | training answers only: answers, right, and the counts of each error type in one sentence |

## People on one phone (13 Dec, user decision; JSON Lines backend)

Up to 4 people share one phone. `user://data/people.json` lists them; each person's tables, `state.json` and `settings.json` live in their own folder, `user://data/people/<id>/`, so one person's rows never mix with another's. The person's id is the `player.id` their rows carry.

| people.json field | Meaning |
|---|---|
| `id` | Random hex id, the same as `player.id` |
| `name` | First name, required, up to 16 letters, unique on the phone (case ignored) |
| `age`, `age_set_on` | Age in years as entered (6 to 99) and the date it was entered; the age used is `age` plus the whole years since `age_set_on`. -1 until asked |
| `color` | Index into the four avatar colours |
| `owner` | True for one person, the first added: they erase everyone's data and clear another person's forgotten passcode. Deleting the owner passes the role to the next person |
| `pass_salt`, `pass_hash` | Optional 4-digit passcode: SHA-256 of salt and code, iterated 1,000 times. Empty when there is none. The digits are never stored |
| `fails`, `locked_until` | Wrong tries in a row; after 5 the person waits 30 s |

`state.json` adds `task_bands`: for a task with age bands, the band its current baseline belongs to. Round 8 (15 Dec) adds `howto_seen` (task id to the time the person first reached Got it on its how-to-play cards), and the player record `games_mode` ("auto" or "choose") and `game_picks` (task ids picked on Choose games; locked ones are skipped when read). Assessment rows of such a task carry `band`. Since 14 Dec a task with an assessment `edition` (Mental Rotation) writes the edition into `band` the same way.

A single-person install (before 13 Dec the files sat straight in `user://data/`) becomes person 1, the owner, on its first start: the list is written first, then each file is moved (never overwritten), so a move cut short finishes on the next start.

## Export and deletion

- Export: all tables of one player to a single JSON file on request (F12 user controls).
- Delete: drop the player's SQLite file. No copy exists elsewhere. With people on one phone (13 Dec): Settings > People deletes one person and their folder; the owner's Erase all data deletes every person, folder and the list.
