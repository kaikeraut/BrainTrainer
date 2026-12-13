# 05 - Data Schema (SQLite, local)

Resolves GDD TODO 9. One SQLite file per player profile, stored under Godot's `user://` directory. All JSON columns hold UTF-8 JSON text. Timestamps are ISO-8601 UTC strings; durations and reaction times are integers in milliseconds unless the column name says otherwise.

## Design rules

- Every trial is stored, including practice and aborted runs, with flags. Nothing is aggregated away at write time; reports are computed from trial rows.
- Ability data (`assessment`, `ability`) is written only by AssessmentEngine. Progression data (`progression`) is written only by the game layer. No table holds both.
- TaskSpecs are versioned; every run records the spec version it ran under so old data stays interpretable.
- No personal data: no name, email, birth date or device identifier. `player.display_name` is optional and local.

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
  aborted               INTEGER NOT NULL DEFAULT 0
);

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
| Calibration (10.3) | trial | accuracy at each confidence level; Brier-style gap |

## Export and deletion

- Export: all tables of one player to a single JSON file on request (F12 user controls).
- Delete: drop the player's SQLite file. No copy exists elsewhere.
