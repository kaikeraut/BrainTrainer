# 08 - The Last Tank as a specialized training mode

The GDD lists an existing game, The Last Tank (`D:\Vineet\RnD\TLT\TheLastTank`, Godot, arcade tank shooter with waves, bosses, themes, merit challenges and Normal/Hard/Nightmare difficulty). The scope document keeps it in v1 only as a **mapping**: which skills it exercises, how it could be scored, and what it would take to plug it into MemoryGame. Nothing in The Last Tank is changed by MemoryGame, and no MemoryGame code depends on it.

## 1. What it exercises

| Skill id | Name | How The Last Tank loads it | Strength of the signal |
|---|---|---|---|
| 1.3.2.1 | Reaction time | Enemy appears / fires -> player fires or dodges. Measured as time from spawn-in-view to first shot aimed within a cone of the target. | Good, but confounded by strategy (waiting on purpose) |
| 1.3.1.4 | Decision speed | Choosing a target among several enemies; choosing when to use a pickup | Moderate |
| 7.3 | Hand-eye coordination | Aiming the turret while moving | Good |
| 7.6 | Fine motor control | Thumb-stick precision (touch) | Moderate |
| 7.8 | Reflexes | Dodging projectiles, mine warnings | Good |
| 1.2.1 | Sustained attention | Long waves without errors | Weak, fatigue-dominated |
| 1.2.3 | Divided attention | Shooting while tracking shields, pickups and the boss meter | Moderate |

Pattern 5.16 (gamified arcade) from the GDD. Umbrella 7 (motor) is v3 in the scope, so this mapping is documentation only in v1; the two cognition skills (1.3.2.1, 1.3.1.4) are already covered by Choice Reaction in v1 with clean measurement.

## 2. Why it is not a v1 task

- **Measurement purity**: a trial has no fixed onset, no fixed expected answer and no fixed response window; everything the engine needs (`stimulus.expected`, `rt_ms`, success rule) is entangled with game strategy, enemy variety and the player's upgrades. The ability index would be unstable and uninterpretable.
- **Difficulty is not a vector**: Normal/Hard/Nightmare multiply HP and damage; they do not step one cognitive dimension at a time, so the staircase and the reach metric do not apply.
- **Assets and build**: it is a separate Godot project with its own autoloads (GameManager, WaveManager, GameConfig). Merging projects is a large job and out of scope.

## 3. How it could be plugged in (v3 design)

1. **Export a scored session from The Last Tank**: at run end, GameManager writes one JSON line `{ts, run_difficulty, waves_cleared, kills, hits_taken, median_spawn_to_shot_ms, dodge_success_rate, duration_s}` to a shared folder (`user://exports/` of the tank app; on Android a content URI handed over by an intent). Compute `median_spawn_to_shot_ms` from existing enemy spawn and first-hit events in BaseEnemy and the player's shoot handler; keep it to enemies that entered the viewport.
2. **MemoryGame import**: a `task` with `generator.type = "external"` and a presentation that launches the tank app via `OS.shell_open` or an Android intent, then reads the exported row. `response.type = "value"`, `measures.primary = "rt_median"`, `assessment = fixed_block` with `score = rt_median`, `direction lower_better`, `sigma_ref` to be fitted from the first users. The task is marked `metadata.tags: ["external", "game"]` and the planner gives it a `cool_down` slot only.
3. **Ability index**: index for 1.3.2.1 is taken from Choice Reaction (clean); The Last Tank row contributes to 7.3 / 7.8 only, which exist in the skill table but are v3.
4. **Difficulty**: map Normal/Hard/Nightmare to D = 0.0 / 0.5 / 1.0 for the reach display; do not adapt it from MemoryGame (the tank game's own unlock rules stay).

## 4. Nothing to do in v1

This document closes the phase 6 item "mapping of The Last Tank to 1.3.2.1 and 7.3 as a specialized mode". No code, no asset, and no change to the tank project.
