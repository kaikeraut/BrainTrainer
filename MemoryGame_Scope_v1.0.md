# MemoryGame - Scope and Phase Plan v1.0

Date: 2026-12-11
Status: Final for v1 planning. Companion to `MemoryGame_GDD_Frozen_Framework_v1.0.docx`.
Scope: This document decides WHAT is built and WHEN. The GDD remains the frozen framework and is not modified by this document. Skill IDs below refer to the GDD numbering.

---

## 1. Purpose

The GDD defines 12 mental-performance umbrellas (about 170 leaf skills) and 12 system foundations. This document selects the subset that is built in each version, the order of work, and what is explicitly left out, so that engineering can start without reopening the framework.

## 2. Selection criteria

A skill is eligible for training and assessment only if all four hold:

1. A validated task paradigm exists for it (lab or clinical).
2. Performance is measurable per trial from accuracy and reaction time.
3. Difficulty can be parameterized continuously on at least one dimension.
4. Practice gains are documented.

A skill that fails any criterion is either measured as an overlay, used as session context, or excluded.

## 3. Versioning rule

- **v1** - trains and assesses a core set inside umbrella 1 Cognition, and builds all 12 foundations at the depth listed in section 7.
- **v2** - adds skills that need only new tasks on the v1 engine. Cost is content, not architecture.
- **v3** - adds features that need new engine infrastructure but can be completed by coding alone. Anything that depends on licensed assets, data agreements, user volume, or external studies is cut.
- **Never** - umbrellas kept only as context or excluded on principle.

---

## 4. Coverage by umbrella

### Umbrella 1 - Cognition

| Sub-domain | v1 trained and assessed | v2 | Left out of v1 and v2 |
|---|---|---|---|
| 1.1 Memory | 1.1.1.1 Short-term, 1.1.1.2 Working, 1.1.3.1 Associative, 1.1.3.2 Recognition and 1.1.3.3 Recall as measures, 1.1.4.1 Visual, 1.1.4.2 Spatial | 1.1.2.2 Retention and 1.1.2.4 Forgetting via spaced retrieval, 1.1.1.3.1 Episodic, 1.1.1.3.2 Semantic, 1.1.3.4 Prospective, 1.1.4.3 Verbal/Auditory | 1.1.1.3.3 Procedural, 1.1.3.5 Contextual, 1.1.3.6 Source, 1.1.4.4 Numerical, 1.1.4.5 Multimodal |
| 1.2 Attention | 1.2.1 Sustained, 1.2.2 Selective, 1.2.3 Divided, 1.2.4 Alternating (via Rule Switch), 1.2.7 Vigilance | - | 1.2.5 Focused, 1.2.6 Spatial (overlap with covered items) |
| 1.3 Processing speed | 1.3.1.1 Perceptual, 1.3.1.4 Decision, 1.3.2.1 Reaction time, 1.3.3.4 Mental calculation | 1.3.3.2 Auditory | 1.3.1.2, 1.3.1.3, 1.3.3.1, 1.3.3.3 Reading |
| 1.4 Reasoning | 1.4.2 Inductive, 1.4.7 Pattern recognition | 1.4.1 Deductive, 1.4.4 Analogical, 1.4.6 Logical, 1.4.10 Probabilistic, 1.4.11 Quantitative | 1.4.3 Abductive, 1.4.5 Abstract, 1.4.8 Spatial, 1.4.9 Causal |
| 1.5 Executive function | 1.5.1 Inhibitory control (1.5.1.1 and 1.5.1.2), 1.5.2 Flexibility, 1.5.4 Task switching, 1.5.5 WM control | 1.5.3 Planning | 1.5.6 Goal mgmt, 1.5.7 Task mgmt, 1.5.9 Reward control. 1.5.8 Self-monitoring is covered by the overlay |
| 1.6 Perception | - (exercised by Flanker Search and Symbol Coding, not scored) | - | All, as a target |
| 1.7 Language | - | 1.7 Verbal fluency, vocabulary (single language) | Remaining 1.7 items |
| 1.8 Visuospatial | 1.8.3 Mental rotation, 1.8.4 Spatial visualization, 1.8.5 Spatial memory | - | 1.8.1, 1.8.2, 1.8.6, 1.8.7, 1.8.8 |
| 1.9 Numerical | 1.9.2 Comparison, 1.9.3 Mental arithmetic, 1.9.5 Fluency | 1.9.4 Estimation, 1.9.6 Numerical patterns | 1.9.1, 1.9.7, 1.9.8 |

### Umbrellas 2 to 12

| Umbrella | v1 | v2 | v3 | Decision |
|---|---|---|---|---|
| 2 Learning | Measured as learning curves (rate of improvement per task) and transfer (assessment change on untrained tasks) | - | - | Not a task target |
| 3 Creativity | - | - | - | Cut (needs an external LLM judge) |
| 4 Emotion | 4.7 Mood as a session check-in only | - | - | Context only |
| 5 Social cognition | - | - | - | Cut (needs licensed face/scene stimulus sets) |
| 6 Motivation | Product motivation layer (streaks, goals) - a feature, not a score | - | - | Never a trained skill |
| 7 Motor | Motor speed as by-product of reaction tasks | - | 7.3, 7.6, 7.8 through The Last Tank as a scored mode | v3 |
| 8 Perception | - | - | - | Duplicate of 1.6, excluded |
| 9 Consciousness | 9.1 Alertness as a session check-in only | - | - | Context only |
| 10 Metacognition | 10.3 Confidence calibration, 10.4 Error awareness as a per-trial overlay | 10.5 Strategy selection, 10.6 Strategy evaluation | - | Overlay then v2 |
| 11 Decision making | 11.7 Time-pressure partly via Choice Reaction | - | - | Cut on 17 Dec (Google Play is strict about anything that looks like gambling in apps for children); 11.7 stays partly via Choice Reaction |
| 12 Problem solving | - | 12.6 Planning and execution (with 1.5.3) | 12.10 Complex problem solving | v2 then v3 |

**Summary:** v1 trains and assesses 16 leaf skills, measures 2 as overlay, uses 2 as context. v2 adds about 16 skills. v3 adds about 4 skills plus platform features.

---

## 5. v1 task set

Thirteen tasks cover every v1 skill. Each task is a data-driven TaskSpec; the game mechanic is a separate presentation layer bound to a Foundation 5 pattern.

| # | Task | Primary skill | Secondary | Pattern (F5) | Core difficulty dimensions |
|---|---|---|---|---|---|
| 1 | Spatial Span | 1.1.4.2 Spatial STM | 1.1.1.1 | 5.3 Sequence | Span length, presentation speed, grid size |
| 2 | Dual N-Back | 1.1.1.2 Working memory | 1.2.3 Divided | 5.1 Recall | N level, stimulus rate, modality count |
| 3 | Grid Recall | 1.1.4.1 Visual memory | 1.1.1.1 | 5.1 Recall | Cell count, exposure time, distractor cells |
| 4 | Pair Association | 1.1.3.1 Associative | 1.1.3.2 Recognition | 5.2 Matching | Pair count, similarity, delay |
| 5 | Vigilance Stream | 1.2.1 Sustained, 1.2.7 Vigilance | 1.5.1.1 | 5.4 Detection | Target rate, duration, stimulus rate |
| 6 | Flanker Search | 1.2.2 Selective | 1.3.1.1 | 5.4 Detection | Distractor count, congruency, set size |
| 7 | Symbol Coding | 1.3.1.1 Perceptual speed | 1.1.3.1 | 5.5 Speed | Symbol count, time limit, similarity |
| 8 | Choice Reaction | 1.3.2.1 Reaction time, 1.3.1.4 Decision | 1.2.1 | 5.5 Speed | Alternatives, inter-stimulus interval, mapping complexity |
| 9 | Stroop Go/No-Go | 1.5.1 Inhibitory control | 1.2.2 | 5.4 Detection | Incongruent ratio, no-go ratio, tempo |
| 10 | Rule Switch | 1.5.4 Task switching, 1.5.2 Flexibility | 1.2.4 | 5.6 Classification | Switch frequency, rule count, cue lead time |
| 11 | Mental Rotation | 1.8.3 Mental rotation | 1.8.4 | 5.8 Spatial | Rotation angle, 2D vs 3D, mirror distractors |
| 12 | Number Sprint | 1.9.3 Arithmetic, 1.9.2 Comparison | 1.3.3.4, 1.9.5 | 5.5 Speed | Operand size, operation mix, time limit |
| 13 | Matrix Completion | 1.4.2 Inductive, 1.4.7 Pattern | 1.4.5 | 5.7 Rule discovery | Rule count, matrix size, distractor similarity |

**Dual-task mode** pairs any two Speed or Detection tasks (5, 6, 8, 9, 12) to train 1.2.3 Divided attention and exercises pattern 5.12 Multitasking.

**Confidence overlay**: before feedback, the player rates certainty (3 levels). Yields 10.3 calibration and 10.4 error awareness on every task at no content cost.

**Session check-in**: one screen with alertness (9.1) and mood (4.7), 3 levels each, stored as session context. Never scored.

**Presentations**: at least four tasks (1, 3, 6, 12) ship with two game presentations in v1 to prove the task-versus-mechanic split.

---

## 6. v1 measurement rules

- **Training mode**: adaptive. Each difficulty dimension runs its own staircase (1-up / 2-down by default, configurable per task). Performance signals: accuracy, median RT, RT variability, error type.
- **Assessment mode**: fixed difficulty ladder per task, same ladder every time. No adaptation within an assessment.
- **Baseline**: first assessment of each task. Reassessment every N sessions (default 10) or on demand.
- **Ability index**: per skill, a z-score of assessment performance against the player's own baseline distribution. No population norms in v1.
- **Game score vs ability**: game score, XP, streaks and unlocks are computed from training trials and never feed the ability index.
- **Content rotation**: all stimuli are procedurally generated from seeds; no fixed item pool.

---

## 7. Foundation depth in v1

| Foundation | v1 depth | Deferred items |
|---|---|---|
| 1 Core architecture | Full | - |
| 2 Difficulty and adaptation | Full for the dimensions in section 5 | 2.6 personalized adaptation beyond per-skill staircase state |
| 3 Measurement | Baseline, training vs assessment, game skill vs ability, cognitive profile | Population norms (cut), cross-task validation (light only) |
| 4 Training session | Full: user-selected duration, warm-up, core, challenge, cool-down, summary | - |
| 5 Task patterns | 9 of 16: 5.1, 5.2, 5.3, 5.4, 5.5, 5.6, 5.7, 5.8, 5.12 | 5.9 v2, 5.10 v2, 5.11 v2, 5.14 v2, 5.16 v3, 5.13 cut, 5.15 cut |
| 6 Task specification | Full | - |
| 7 Player model | Profile, ability profile, skill history, strengths/weaknesses, difficulty history, long-term progress | 7.6 learning progress (basic), 7.7 preferences (basic), 7.8 rules (basic) |
| 8 Feedback | Immediate, performance, progress, streaks, motivation-safe | 8.2 delayed and 8.3 corrective (v2), 8.8 challenge/achievement (basic) |
| 9 Progression | Player and skill progression, basic unlocks, milestones, rewards | 9.7 competition (v3), 9.8 long-term goals (v2) |
| 10 Content library | Task library, domain mapping, difficulty, training and assessment variants, tags, rotation | 10.8 age/ability adaptation (v3, except Number Sprint's age bands: v1 since 13 Dec), 10.10 expansion pipeline (v2) |
| 11 Data and analytics | Trial, session, task performance, skill data, assessment history, trend, error analysis, basic effectiveness, basic reports | 11.8 retention analysis (v2), 11.10 full reports (v2) |
| 12 UX and accessibility | Onboarding, controls, visual accessibility, difficulty comfort, device adaptation | 12.4 auditory and 12.6 cognitive accessibility (v2), 12.5 motor (v3), 12.7 localization (v3), 12.8 age-appropriate (v3, except Number Sprint's age bands: v1 since 13 Dec) |

**Platform decisions for v1**: Godot 4, GDScript, Android first (portrait, touch); the same build runs on desktop in a portrait window for development and review. Local-only storage (JSON Lines files plus a state file; the SQLite schema in design/05 is the documented equivalent and a v2 backend), no accounts, no network. Privacy is satisfied by never leaving the device. Since 13 Dec up to 4 people share one phone, each with their own data folder: local profiles, not accounts.

---

## 8. v1 phases and exit criteria

Estimated total: about 13 weeks for one developer.

| Phase | Duration | Deliverables | Exit criterion |
|---|---|---|---|
| 1 Design freeze v1.1 | 1 week | Canonical skill ID table with aliases, task anatomy, TaskSpec schema, difficulty and assessment math, data schema, local-only privacy decision | Three tasks fully written in the schema |
| 2 Engine vertical slice | 2 weeks | Godot 4 project, TaskRunner state machine, DifficultyEngine, TrialLogger (JSON Lines), PlayerProfile, Spatial Span playable | A 5-minute session runs, difficulty adapts, trials are on disk |
| 3 Measurement | 2 weeks | Assessment mode with fixed ladders, baseline flow, ability index, cognitive profile screen | Baseline, train, reassess loop works on three tasks |
| 4 Task library | 4 weeks | All 13 tasks with training and assessment configs, dual-task mode, confidence overlay, four tasks with two presentations | Every v1 skill has a task; all tasks pass a 30-trial smoke session |
| 5 Session and motivation | 2 weeks | Duration-fitted SessionPlanner, feedback rules, streaks, unlocks, session check-in | A user can choose 10, 20 or 30 minutes and get a coherent session |
| 6 Reports, accessibility, The Last Tank | 2 weeks | Trend and error reports, accessibility settings, mapping of The Last Tank to 1.3.2.1 and 7.3 as a specialized mode | Internal beta build |

**Task anatomy (fixed for all tasks)**: start, instructions, stimulus, interaction, response, measurement, feedback, completion.

**Resolves GDD TODO items**: 1, 2 (phase 1); 3, 4, 5 (phase 3); 6 (phase 4); 7, 8 (phases 2 and 6); 9, 10 (phase 1).

---

## 9. v2 scope

User decision, frozen on 2026-12-17; it replaces the 11 Dec list (see the change log). Order is build order. Sizes are rough: small, medium or large. The IDs after each name are the GDD skills it trains; none of them moves a skill between versions.

1. **Memory tips on Home** (small) - 10.5 Strategy selection and 10.6 Strategy evaluation, as tips only: whether players use them is not tracked. One tip a day, only on Home, under the greeting and above the level bar. Each tip is about one game, says what to try and promises no result.
2. **Remember it at the end** (small) - 1.1.1.3.1 Episodic, answered by 1.1.3.2 Recognition. A Start session opens with 3 words to remember; after the session's games, before the scores, the player picks them out of 9. More words as the player gets better. Start sessions only. Saved like a game, with a score, Reports charts, a Profile row and its own page, but not on the Games list.
3. **Pair Review** (medium, working name, opens at level 13) - 1.1.2.2 Retention and 1.1.2.4 Forgetting through spaced retrieval, foundation 11.8. Fixed symbol-word pairs. Each play first asks the pairs due today (a symbol; the player picks its word from 4), then teaches 2 new pairs; on the first day it only teaches. A right answer brings the pair back after 1, then 3, then 7 days; right after 7 days, the pair is kept and leaves the game. A wrong answer shows the pair again and brings it back the next day. Harder: more new pairs at a time. Score: today's pairs remembered; its page shows the pairs kept. Auto adds it to Start sessions on days when pairs are due. Needs its own fixed pairs and more symbols than Pair Association's 12.
4. **Listening game** (large, opens at level 14) - 1.1.4.3 Verbal/Auditory memory. It also brings the audio layer, the phone's own voice, which 1.3.3.2 Auditory speed needs later. The voice reads a message, such as "Meet Ravi at gate 4 at 7:15 and bring the blue folder", then asks 2 to 3 questions with choices. Harder: longer messages, up to about 2 minutes. Messages are built from lists of names, places, times and things. Before each play the screen says "Use headphones or find a quiet place."; the phone's sound must be on. First step: check that the voice works and sounds clear on the iQOO.
5. **Reading game** (small once item 4 exists, opens at level 15) - 1.1.4.3 Verbal memory, from text. The player reads at their own pace and taps Done; the text hides and 2 to 3 questions follow. Harder: longer texts with more new facts. It uses item 4's messages as text.
6. **Levels and rewards** (medium) - foundation 9 Progression, with 9.8 long-term goals. Levels rise slower; the numbers, and what happens to levels already reached, go to the user before building. Every 5 levels a ring around the profile circle and a name: Starter (1, no ring), Scout (5), Explorer (10), Pathfinder (15), Ranger (20), Navigator (25), Pioneer (30), Captain (35), Champion (40), Hero (45), Master (50), Legend (60). Bronze, silver and gold each come as a thin ring, a ring with gems and a double ring; Master is glowing gold, Legend glowing gold with a star. The person keeps their own circle colour, and the newest ring is always worn. The ring shows on Who's playing and Profile; the name goes before the level there and on Home's level bar, for example Pathfinder - Level 15. The end screen says "New look: ..."; Profile shows the next one ("Next: Ranger at level 20"). Today's 10 achievements stay as they are.
7. **Names and Faces** (medium, working name, opens at level 16) - 1.1.3.1 Associative. The player meets a few people, each a face the app draws from parts (no photos), a name and one fact. They come back in a new order, and the player picks each name from 4, later the facts too. Harder: more people.
8. **Flip and Match** (small, working name, opens at level 17) - 1.1.4.1 Visual and 1.1.4.2 Spatial. Cards lie face down; the player turns two at a time and finds all the pairs in as few turns as possible. Harder: more cards and pictures that look alike. Score: the turns taken against the fewest possible.
9. **What's New?** (small, working name, opens at level 18) - 1.1.1.2 Working memory, 1.1.4.1 Visual. Pictures show and hide, then come back in new places with one added, and the player taps the new one. One more each round, until a miss. Score: how many things the player kept track of.
10. **Group It** (small, working name, opens at level 19) - 1.1.1.3.2 Semantic. Words come one at a time and the player sorts each into its group, such as fruit, tools or places, then picks the words seen from a longer list.
11. **Breathe** (small to medium) - not a trained skill: no score and no levels (umbrella 4 stays context only, section 11). A fifth tab, before Settings: Home, Profile, Reports, Breathe, Settings, with its own drawn icon.
    - Before Start: Box or Sigh, the seconds with - and +, and 1 to 15 minutes. Box: Breathe in, Hold and Breathe out, one Hold for both holds, 0 allowed; default 4, 4, 4. Sigh: Breathe in 3 and Breathe out 6 by default; the short second breath in is always 1 s. Each value 1 to 10 s, Hold 0 to 10. The last settings are remembered. The screen says "If you feel dizzy, stop and breathe normally."
    - While breathing: the tab bar hides, the screen stays on, an x stops early, and the sky turns slowly from night to sunrise. The step word (Breathe in, Hold, Breathe out) and a short cue sit below the shape. When time is up, the breath in progress finishes.
    - Box: a square with one dot per second of each step along its side, labelled Inhale up the left, Hold along the top, Exhale down the right and Hold along the bottom. A light goes round once per breath; each dot glows as the light reaches it, and while the light crosses the next side, the side before fades dot by dot in the order it lit. The label of the side the light is on is warm, the others faint.
    - Sigh: a soft circle grows and turns warm on the breaths in and shrinks back to teal on the breath out, with a count inside, while a dot goes round a circle.
    - End: "Well done!", the minutes and this week's minutes, with Again or Done. Each break is saved, so Profile can show minutes this week. No sound and no vibration.
    - Screen words say what to do, not what it fixes. Both patterns were compared in Balban et al. 2023 (Cell Reports Medicine). The Play Store health form's "Stress Management, Relaxation, Mental Acuity" group already covers it.

**Later** (still v2, after the 11 items)

- Remember to do something later - 1.1.3.4 Prospective.
- Grids coming back days later - Grid Recall in item 3's spaced retrieval.
- Reasoning puzzles - 1.4.1, 1.4.4, 1.4.6, 1.4.10, 1.4.11. The largest v1 gap.
- The tower game - 1.5.3 Planning, 12.6, pattern 5.9.
- Number estimation and patterns - 1.9.4, 1.9.6.
- Word games - 1.7 verbal fluency and vocabulary, single language, pattern 5.14.
- Behind-the-scenes work - 8.2 delayed and 8.3 corrective feedback, 7.8 personalization rules, 10.10 content expansion pipeline, 11.10 full reports, patterns 5.10 and 5.11, 12.4 and 12.6 accessibility, the SQLite backend.

**Dropped:** the risk game (11.2, 11.6, pattern 5.13). Google Play is strict about anything that looks like gambling in apps for children.

---

## 10. v3 scope

Rule: needs new infrastructure, but completable by coding alone. Anything that requires licensed assets, data agreements, user volume, or external studies is cut.

**Kept in v3**

- The Last Tank as a scored training mode - 7.3, 7.6, 7.8, pattern 5.16.
- Cloud accounts and sync - profile survives across devices. Pure code plus hosting.
- Optional competition and leaderboards - 9.7. Depends on accounts.
- Localization framework - 12.7. The framework is code; translations are supplied later.
- Age and ability adaptation - 10.8, 12.8, beyond Number Sprint's age bands (v1 since 13 Dec).
- Motor accessibility - 12.5.
- Complex problem solving - 12.10.

**Cut from v3**

- Creativity 3.x and pattern 5.15 - open-ended answers need an external LLM API as judge.
- Social cognition 5.x and emotion recognition 4.1 - need licensed face and scene stimulus sets.
- Population norms - need user volume and a data agreement.
- Transfer-of-learning studies 2.8 - need users and a study design.
- Any clinical or diagnostic use.

---

## 11. Never planned as trained skills

- 9 Consciousness (except 9.1 as check-in).
- 6 Motivation - stays a product feature, never a score, per the frozen principle that rewards remain distinct from cognitive improvement.
- 4 Emotion regulation and related (4.3 to 4.9) - 4.7 mood as check-in only.
- 8 Perception as a separate umbrella - duplicate of 1.6.
- 2 Learning as a task target - measured only as curves and transfer.
- 3 Creativity - cut, see section 10.

---

## 12. Canonical ID and alias policy

The GDD contains duplicate entries. Frozen sections are not edited. Instead, each duplicate pair gets one canonical ID and one alias; every TaskSpec tags the canonical ID only.

| Canonical | Alias |
|---|---|
| 1.6 Perception | 8 Perception |
| 1.1.4.2 Spatial memory | 1.8.5 Spatial memory |
| 10.1 Self-monitoring | 1.5.8 Self-monitoring |
| 6.5 Delay of gratification | 1.5.9 Reward control |
| 10.5 Strategy selection | 12.5 Strategy selection |
| 4.1 Emotion recognition | 5.2 Emotion recognition in others |
| 1.8.3 Mental rotation | 1.4.8 Spatial reasoning (partial) |

The full table is produced in phase 1.

---

## 13. Change control

- This document is final for v1 planning. Moving a skill between versions requires an entry in the change log below.
- The GDD stays frozen; it is referenced, never edited, by this document.
- Phase exit criteria are the definition of done; a phase is not complete until its criterion is demonstrated in the running build.

### Change log

| Date | Change | Reason |
|---|---|---|
| 2026-12-11 | v1.0 created | Finalize v1, v2, v3 scope |
| 2026-12-11 | Creativity moved from v3 conditional to cut | Requires an external LLM API, which fails the coding-only rule |
| 2026-12-11 | Platform changed to Android first, portrait | Desktop build kept at phone ratio for review only |
| 2026-12-11 | v1 storage is JSON Lines plus state.json; SQLite backend moves to v2 | No SQLite addon available offline; the design/05 schema stays the logical model |
| 2026-12-12 | Phases 3 to 6 implemented: 14 tasks, assessments, sessions with unlocks and achievements, reports, settings, The Last Tank mapping (documentation only) | Overnight build for review |
| 2026-12-12 | Dual N-Back ships with one presentation; Rule Switch reaction time includes the cue lead | Second presentation deferred to polish; documented in the task spec |
| 2026-12-12 | Daily reminder notification added to v1 | User decision. One local notification a day at a time the player picks, only if they have not trained that day; nothing leaves the phone. Needs native Android code (a small plugin), which likely means switching the export to a Gradle build; to confirm when built |
| 2026-12-12 | Product name Avadhan, tagline "Tune your mind" | User decision. Avadhan is Sanskrit for attention and recalls Avadhanam, the South Indian art of attention and memory feats. Marketing must not promise to make anyone an avadhani. MemoryGame stays the working title in the GDD, repository and Godot project until the UI stage renames the launcher label and Android package. App icon not chosen yet; concepts are on the design canvas |
| 2026-12-12 | Logo: Brain sunrise | User decision, mark 19 of the 24 on the "Avadhan logo marks" page: an amber brain rising over a horizon, with rays, on deep navy (#121634, #F5B454). It replaces the first-draft grid icon. Redrawing it to the Android adaptive-icon rules and replacing icon.svg happen at the UI stage |
| 2026-12-12 | UI decisions: dark theme only, bottom tab bar, next round waits for a tap, points and XP stay | User decisions on the design review. Tabs are Home, Profile (with Assessments), Reports and Settings. No light theme in v1 |
| 2026-12-13 | Avadhan UI, name, tagline and icon applied | The app, launcher label and window are named Avadhan; the launch screen carries "Tune your mind"; the Brain sunrise mark is the launcher icon (adaptive, monochrome and legacy) and the boot splash. Dark theme, bottom tab bar, round breaks that wait for a tap, new Launch, Welcome and Assessments screens. Android package id changed to in.vineetprakashsingh.avadhan (user decision, 13 Dec), so it installs as a new app and does not see the old build's data. Task specs gained optional player-facing `instructions` and `reminder` text (schema and design/03 updated). The daily reminder and the JSON export stay in v1 scope but are not built yet: each needs an Android plugin. Details and judgement calls in REVIEW_2026-12-13.md |
| 2026-12-13 | Text size and colour-blind settings removed | User decision on the 13 Dec feedback. Text size scaled the whole screen, not only the text. The colour-blind palette turned the red circle orange while the RED button stayed red. Every colour-coded stimulus and its answer buttons now share one standard palette. Removes those two parts of the GDD comfort settings (F12); reduce motion, left-handed and sounds stay |
| 2026-12-13 | Settings: About page, plain version line | User decision. Settings ends with "Avadhan 0.2.0" (the GDD note is gone). About shows the logo, name, tagline, version, the privacy line, the developer Vineet Prakash Singh and kaikeraut@gmail.com, which opens the mail app |
| 2026-12-13 | Session clock starts at the first training task | User decision. The countdown no longer runs during the first instructions page or an assessment part |
| 2026-12-13 | Confidence prompt once per round | User decision: the prompt was asked after every trial. Now one random trial per round in every training task (was every trial, in two tasks); never in assessments. Calibration (10.3) and error awareness (10.4) now draw on all 14 tasks |
| 2026-12-13 | Tasks unlock by player level | User decision. Spatial Span, Stroop Go/No-Go and Number Sprint are open at the start. Each new player level (500 XP) opens the next task: Flanker Search, Pair Association, Choice Reaction, Mental Rotation, Grid Recall, Symbol Coding, Vigilance Stream, Matrix Completion, Rule Switch, Dual N-Back, Dual Task. Locked tasks show greyed out with their level. The 20-minute session unlocks with 5 tasks. Replaces the unlock-after-runs rules |
| 2026-12-13 | Assessments in three parts of about a minute | User decision. Every baseline and check-up is three parts of about 1 min, marked 1/3, 2/3, 3/3. Before, it was one sitting of 1.6 to 4.8 min, and a baseline needed two assessments. After each part the player picks "Next part now" or "Later". A waiting part, or a new task's first baseline part, opens the next session outside its clock. Ladders carry the climb across parts and start a fresh climb in the next part after one ends; the score is the mean of the climbs. Fixed blocks pool all three parts. The baseline index is the first finished series, provisional until part 3 (design/04 4.3). To fit, Spatial Span, Grid Recall and Matrix Completion use 2 trials per level and Dual N-Back 14 (spec version 2) |
| 2026-12-13 | Stroop Go/No-Go: grey rule made clearer | User decision on the 13 Dec feedback (a grey word, but no grey button). Grey stays the no-go signal: don't tap. The word card reads "Tap the ink colour. Grey: don't tap."; tapping a colour on a grey word shows "Grey: don't tap" instead of "Not quite"; both instructions pages show a sample grey word marked "Grey: don't tap". The response window stays as it is until it is checked on a phone |
| 2026-12-13 | Games list: replay one game | User decision. A Games row under Start session on Home opens a list of every game in unlock order: open games have Play, locked ones show their unlock level. A replay goes straight into the game (no check-in, no clock, no assessment part) and plays one round at a time, then "Another round" or "Done". XP and the game's difficulty count as in training; a replay starts one step easier, like a core slot. It is not a session: the session count, check-up timing and streak do not move. Stored as a session row of kind free_play, so Reports counts its minutes |
| 2026-12-13 | Android back and Esc go one step back | User decision on the 13 Dec feedback: back from Settings closed the app, and it did so on every page. Home, Welcome and the launch screen: back closes the app. Profile, Reports and Settings go Home (an open "Erase all data?" question is cancelled first); About goes to Settings; Games goes Home; Assessments goes back to where it was opened from (Home or Profile), and so does its arrow; Summary does what Done does. During a game (session, replay or assessment part), back asks "End session?" with Keep playing / End session: the clock stops, the item on screen is dropped and not stored, and Keep playing carries on with a new one; End session works like X. Back again means Keep playing. On the desktop, Esc does the same as back |
| 2026-12-13 | Scrolling: a drag from anywhere moves the page | User decision on the 13 Dec feedback ("scrolling is not working"): on a phone a page moved only when the drag started in the thin gaps between cards; a drag on a card, row, chart or button did nothing (Godot lets those keep the finger by default; not caused by the back change, which was tested switched off). Now a drag that starts anywhere moves every scrolling page, including the instructions page before a game. A tap still presses, also when the finger wobbles a little (about Android's own 8 dp allowance); a drag that starts on a button moves the page and does not press it |
| 2026-12-13 | Leaving the app during a game pauses it | User decision on the same feedback: the Home button, switching apps, the screen going off, a call or the notification shade open "End session?" as back does. The clock stops and the item on screen is dropped (its answer time would have included the time away). Coming back finds the sheet open: Keep playing or End session. Outside a game nothing changes |
| 2026-12-13 | People on one phone: up to 4, each with a name, an age and an optional passcode | User decision on the 13 Dec request (all recommended answers; screens approved as drawn). Each person has their own data folder: level, XP, streak, baselines, difficulty, unlocks, achievements, Reports and settings never mix. Who's playing opens the app when two or more people are here or the only one has a passcode; Switch person is on Profile; Settings > People adds, edits and deletes. Name required (up to 16 letters, no two the same); age 6 to 99, going up by one each year by itself. The first person is the owner: only they erase everyone's data and clear someone else's forgotten passcode; the owner's own forgotten passcode can only be solved by deleting the owner. The passcode is 4 digits on the app's own pad, kept as a salted hash; 5 wrong tries wait 30 s; asked when choosing a person and before opening their page, not when coming back to the app. A single-person install becomes person 1, the owner, and is asked their age once. These are local profiles, not accounts: nothing leaves the phone |
| 2026-12-13 | Number Sprint adapts to age: GDD 10.8 and part of 12.8 move from v3 to v1 | User decision on the same request. Four age bands set Number Sprint's sums, numbers, time per answer and check-up: 6-7 (+ then -, up to 20, 10 s down to 5 s; check-up up to 15, + and -, 8 s), 8-9 (+ and -, up to 50, 8 s to 4 s; check-up up to 30, 6 s), 10-12 (+, - and x with tables to 10, up to 99, 6 s to 3 s; check-up up to 50, 5 s), 13 and up as before. Adaptation works inside the band. A new band (a birthday, an edited age) starts a new Number Sprint baseline. Only Number Sprint changes with age; other tasks and ability adaptation stay in v3 |
| 2026-12-14 | Plain words on every screen, for a reader of 10 to 12 | User decision on the 14 Dec feedback: Profile and Reports used the design documents' words and could not be understood. Every screen now says game (was task), starting point (was baseline), Difficulty reached (was reach), answers (was trials) and typical answer in seconds (was median ms); "interference cost" is gone; Core reads "Main game". Assessment stays (check-up was proposed and dropped: it sounds medical), and anything earned by level unlocks. Results are shown in the game's own unit and compared with the player's own start: "Better than your start: about 5 squares now, 4 at the start", or About the same as, or Not as good as; a change of half a reference spread (7.5 index points) decides. Only the words change: the index, reach, staircase and assessment rules in design/04 stay as they were. No screen claims that playing improves anything: a game checks and challenges a skill (user decision on Q2) |
| 2026-12-14 | Profile and a page for each skill | User decision (14 Dec questions Q1 to Q18, all recommended except Q2; mockups 1 and 2 approved, with Your numbers moved first; the 21 skill texts approved). Profile: one plain opening line; At a glance with Strongest here and Most room to grow (by Difficulty reached, each trained game once) and Most improved (from 3 assessments); the open skills by group, each with its starting point or latest result in the game's unit and Difficulty reached with a bar; locked skills fold into one line ("10 more skills unlock between Levels 6 and 12"). The weekly trend moves to Reports. Tapping a skill opens its page: Your numbers (starting point, next assessment, and how Difficulty reached is worked out from the player's own settings), then what it is, why it matters, five places you use it and In Avadhan (the game that checks and challenges it), with a Play button that starts that game as Games does. A locked skill's page shows "Unlocks at Level N". The texts are in data/skill_texts.json, checked by the validator |
| 2026-12-14 | Reports in plain words, with numbers on every chart | User decision (mockups 3 to 5 approved). One plain line under every heading. Minutes trained: the last 7 days as bars with the minutes on top and the day underneath, weeks under All; assessments count too. A minute is time on screen answering: instructions, round pages and pauses are left out; games played before 0.3.0 count from their first answer to their last. One card per game: assessments in the game's own unit with the starting point as a straight line and up always better (faster times sit higher), the next assessment's date, both lines when the starting point changes, and one line on how it is measured before it exists (Vigilance Stream keeps its 100-point scale); the trend per month from 3 assessments; difficulty reached after each game, with dates; mistakes in one sentence with counts, from training answers only. "When you felt sure, were you right?" in plain sentences with counts, each level only from 10 answers |
| 2026-12-14 | Difficulty shown during play and after each round | User decision: a bar during play that moves with every change (the user's choice over my recommendation of the round pages only); mockup 7 approved. A thin Difficulty bar with its percent sits under the answer dots and slides at each change, with a small up or down arrow for a second. Assessments do not show it. The page between rounds and the end of a game say "Difficulty up: 14% -> 43%" (or down, or steady) with a bar marking start and end, every setting that changed ("Time to answer: 0.75 s, was 1.05 s") and those that did not. All 42 game settings have plain names in their game files ("Response window" reads "Time to answer"), checked by the validator. Titles read "Game 2 of 3", an assessment part shows "part 1 of 3", and "Round 1 of 1" is dropped. Spatial Span and Grid Recall say squares (was cells); Dual N-Back's instructions give the real number of steps back |
| 2026-12-14 | Fixes: each game's own starting point on Reports; a game stopped before its first round | User decision (Q15). Reports drew a game's assessments against another game's starting point, so with two games assessed Spatial Span showed 145 instead of 100; each game now uses its own. A game stopped before its first round ended kept no difficulty on Profile but drew a dot on Reports; now it counts for difficulty nowhere (its task_run row says kept false), and its minutes still count. Both have tests |
| 2026-12-14 | Mental Rotation: assessment levels 7 and 8, and a new starting point | User decision (14 Dec): the first starting point was the top level, 6 of 6, so later results could not show a change. Level 7 is 180 degrees, 7 blocks and 4 s to answer; level 8 the same with 3 s; both inside the hardest training settings. Spec version 2, assessment edition "8-levels": rows from the first edition stop counting, so the next series, from the player's next session in three parts as usual, sets a new starting point. The old one stays on the Reports chart, greyed. A new Number Sprint age band and a new assessment edition are the only things that start a new starting point (Q8) |
| 2026-12-14 | Play Store: publish as an app in the Education category | User decision. Lumosity, Elevate, Peak and NeuroNation are all listed as apps in Education. To expect when publishing: Google's health apps form (brain training games sit in its "Stress Management, Relaxation, Mental Acuity" group) and the target ages question (children from 6 can have a profile, and choosing under 13 brings Google's rules for children's apps) |
| 2026-12-14 | Version 0.3.0, Android version code 2 | User decision: round 7 is a major change. Rounds 1 to 6 were 0.2.0 (code 1). The launch screen, Settings ("Avadhan 0.3.0") and About show it |
| 2026-12-15 | Taps count the moment a finger touches | User decision on the 15 Dec feedback (point 9: an orange "too slow" after an answer was given). Buttons answered when the finger lifted, so a touch in time with a late lift was lost as too slow, and only one finger counted. Every game's buttons and grids now answer on touch, with any finger. A part-right answer in Dual N-Back, Dual Task and Grid Recall shows red ("Not quite"), not orange. Spatial Span and Grid Recall take taps as soon as the last light goes off; Grid Recall ignores a second tap on a square already tapped, Spatial Span a second tap straight after the first on the same square (a square never lights twice in a row). Answer times read a little faster than before |
| 2026-12-15 | New scoring for Dual N-Back, Dual Task and Vigilance Stream | User decision ("Yes, both", then "fix the scoring for other games which mentioned as well"; mockup 10 approved with its choices A, B and C). A turn with nothing to tap counted as right, so doing nothing scored about 50% in Dual N-Back, 25 to 50% in Dual Task and 75% in Vigilance Stream. Now only what should be tapped counts: score = (caught - wrong taps) / everything that should have been tapped, never below 0. A turn with nothing to tap and no tap gets no dot and no points. The round and end pages show what was caught ("Matches caught: 9 of 12"; Dual Task "right taps", Vigilance Stream "X's caught") and "Wrong taps: 2"; the answer key says missed. A round of 80% or better makes the game harder and under 50% easier, in all three; Dual N-Back's assessment passes a level at 60%. Dual N-Back and Dual Task have a new assessment edition, so their starting points are measured again; Vigilance Stream's assessment keeps its 100-point scale. Dual N-Back stays, with its start of 2 steps back, place and colour. Also: practice turns come in each person's first training game of a game, even after an assessment of it, and the top line says "Practice 3 of 6" in every game |
| 2026-12-15 | Time to settle when a game's screen changes | User decision on the 15 Dec feedback (point 3, sudden difficulty jumps: option A). When a harder or easier step adds or removes a button, arrow, symbol, kind of sum or row of squares, the new look shows on its own for 1.5 s before the next item, with a line naming it ("New colour: BLUE", "Bigger grid: 4 by 4"), and the next 3 answers cannot change the level. Choice Reaction, Flanker, Symbol Coding (its key is no longer reshuffled), Number Sprint, Spatial Span and Grid Recall; it also shows when the grid grows between assessment levels. Flanker's side arrows now come in pairs, so its rows have 3, 5 or 7 arrows; a saved row of 4 or 6 moves down to 3 or 5 |
| 2026-12-15 | How to play: 4 picture cards for every game | User decision on the 15 Dec feedback (point 1; mockups 6, 7 and 9 approved). Each of the 14 games has 4 cards, each a picture and a short line. They show the first time each person meets a game, assessments included, before its rules page, with Back and Next and no Skip; Got it marks them seen for that person. The rules page has a "How to play" button that shows them again, with Skip. Dual N-Back's cards use the player's number of steps back |
| 2026-12-15 | Game pictures, and the Games list in groups | User decision (mockups 1, 2 and 3 approved). Every game has its own picture, drawn in the app. It shows on Games, on Profile next to each skill, on a skill's page, on Assessments, on the rules page next to the game's name, and on a top line with the game's name on the pages between rounds, between assessment parts and after a game, so a headline such as "Nice and steady" is not read as a game's name. Reports gets pictures in its own round. Games lists the games under Profile's 7 skill groups, each game once under its main skill and in unlock order within its group; this replaces "every game in unlock order" (13 Dec). Locked games are faded |
| 2026-12-15 | Home: Auto or Choose games | User decision on the 15 Dec feedback (point 8; mockups 4 and 5 approved). Home asks "Which games?": Auto plans the session as before; Choose games opens a page to pick from the open games. The app sets the order: the quickest game first, a little easier, then by need. Every picked game gets a round; when the picks take less than the session, more rounds fill the rest; when they need more, Home says so in orange and suggests a longer session or other games, and Start waits (no game is dropped). If the time runs out before every picked game has been played, each one left still gets one round. Going back to Auto keeps the picks for next time |
| 2026-12-15 | Leaving a game before the first answer counts nothing | User decision on the 15 Dec feedback. End session before the first answer goes straight back to where the game was started (Home, Games, the skill's page or Assessments): no end screen, and no streak, session or Reports entry. This replaces "End session always shows the end screen" (12 Dec). After at least one answer, practice included, the end screen shows as before, and its title counts the time spent answering, in seconds under a minute ("40 seconds well spent"). A game left before its first answer is left out of the end screen and of Reports |
| 2026-12-15 | Version 0.4.0, Android version code 3 | User decision: round 8 changes how three games score and adds pictures, cards and Choose games. 0.3.0 was code 2. The launch screen, Settings ("Avadhan 0.4.0") and About show it |
| 2026-12-16 | Grid games: pressed squares stay lit, one circle per press, the right answer all at once | User decision on the 16 Dec feedback. In Spatial Span and Grid Recall a pressed square stays lit until the answer is done, so a player sees that each press counted (before, it flashed and went dark, and a player who pressed again got the order wrong). In Spatial Span each press that counts adds one small circle in the middle of the square, side by side, 3 to a row, so a square that comes twice shows 2 circles. After a wrong answer the right squares all light up at once instead of one by one: in Spatial Span each shows its place in the order ("1, 3" on a square that came twice), for 1.5 s, or 0.3 s a square for longer orders; Grid Recall shows them without numbers for 1.5 s. Part of 0.4.0, which is not on a phone yet |
| 2026-12-16 | Reports: How you felt, two charts from the check-in | User decision on the 16 Dec feedback (sketch A of three; built without a mockup at the user's request). Reports shows a How you felt card below Minutes trained with two separate charts, Alert (Sharp, OK, Tired) and Mood (Good, Neutral, Low), for the last 7 days with one dot for each session: a day with two sessions gets two dots side by side, and the line breaks over a day with no session. Only sessions started from Home have a check-in (free play and assessments do not ask). With no check-in in the last 7 days the card says so instead of drawing empty charts. Still never scored. Part of 0.4.0, which is not on a phone yet |
| 2026-12-16 | Version 0.5.0, Android version code 4 | User decision: bump after the 16 Dec changes (grid games: pressed squares stay lit, one circle per press, the right answer at once; Reports: How you felt). They were first planned as part of 0.4.0; 0.4.0 (code 3) never went on a phone, so 0.5.0 is the next build the phones get. The launch screen, Settings ("Avadhan 0.5.0") and About show it |
| 2026-12-16 | Play score: one score from 0 to 1000 for every play and the assessment | User decision (the user's plan in the 16 Dec Reports discussion; the formula approved as derived). Every play gets a score from its answers: the difficulty at which the player would get 3 in 4 right, 1000 being the hardest settings. At one difficulty D: score = 1000 x D + 83 x ln((R - g x N + 1/2) / (3 x (W + 1/2))), with R right, W wrong (no answer counts as wrong), N all answers and g the chance that a random tap is right; so 3 in 4 right at D gives 1000 x D, and each doubling of right to wrong moves the score by 58. When the difficulty changes during a play the same rule is solved answer by answer (slope 12). D is the stored difficulty index. Speed: in a game with a time limit, when 19 of 20 right answers beat the limit, the faster time counts as harder, never past the hardest setting. Luck: 1 in the buttons shown (Choice Reaction its colours, Symbol Coding its digits, Number Sprint 2 or 4), 1 in 2 on a turn to hold back, 1 in 2 in Rule Switch (the cue leaves 2 buttons), none for tapped orders; catch games (Dual N-Back, Dual Task, Vigilance) count each target as a question, right = caught - wrong taps, not below 0. Practice answers do not count. The assessment's score uses the same formula over the answers of all its parts, so a later play compares with it directly. Checked on simulated players before the build: a fast random tapper gets 0 in Stroop and about 150 in Flanker against about 450 to 600 for careful play; play and test agree within about 35 points in 11 of 14 games; Rule Switch's test sometimes lands at luck level and needs a look. Stored with each play (task_runs.play_score), each assessment row (play_score) and each answer's number of buttons (trials.options_n). Not shown on any screen yet: where and how it is shown is the next question. Not on a phone yet |
| 2026-12-16 | Difficulty: every setting can come back down in the next play | Found while deriving the play score and approved with it. Each play started with an empty memory of the steps it had made harder, and the easier start of a play moved only the first setting, so the other settings could only climb from play to play (Symbol Coding reached 9 symbols with about half right; Spatial Span's difficulty reached rose from 23% to 50% with no gain). Now the steps made harder and the turn pointer are kept with the difficulty (design/04 section 3.1 already keeps them for one play); the easier start takes back the last steps made harder, and the challenge start makes the next setting in turn harder. A setting you can see (more colours, more side arrows, a bigger grid, take-away sums, more symbols) is left as it is at the start of a play: it changes during play, where its new look shows first and 3 answers can't change the level (the 15 Dec rule). Saves from before get their steps rebuilt from their settings, in the game's order. A setting such as 0.2 read back from the save no longer counts as moved, so the steps are kept between app starts (found by code review). In simulated players the settings now move both ways and right answers stay at about 3 in 4. Not on a phone yet |
| 2026-12-16 | Reports and each game's page show the play score | User decisions in the 16 Dec Reports discussion, built from the mockup the user approved ("Build it"). Reports: Your skills comes first, one bar per game played: its score, the average of its last 3 plays, with the difficulty reached written beside it, highest first, an arrow for the change since 2 weeks ago (a change under 30 points reads as about the same), Going well on the top 2 and Practise more on the bottom 2, then a Practise next card naming the lowest score. Tapping a game opens its page, and back returns to Reports. Minutes trained, How you felt and When you felt sure stay as they were. The per-game cards (starting point, chart of assessments, difficulty points, mistakes) left Reports ("Move them"; the mistakes text dropped). Each game's page: Difficulty reached with one plain line for each way the game gets harder ("6 in 10 now - the most is 8 in 10") instead of the table, sum and training note ("Use plain lines"); then Day, Week and Month buttons over two graphs, the score and the difficulty reached, each dot the average of that day's, week's or month's plays, with the first assessment's score as a dashed line ("Test: 365"). The assessment lines (starting point, latest, next) left the page. Every play is kept with its time, score and difficulty; plays saved before the score existed get a score worked out from their saved answers. Profile's At a glance ranks the games by the same score. An assessment's result now says its score ("Your score is 365. That's your starting point ..."; later ones name the first one's score). Not on a phone yet |
| 2026-12-16 | Version 0.6.0, Android version code 5 | User decision: bump, commit, tag and install on the iQOO after the Reports round (a play score for every play and assessment; every setting can come back down; Reports' Your skills and Practise next; each game's page with plain lines and Day, Week and Month graphs). 0.5.0 (code 4) never went on a phone, so 0.6.0 is the next build the phones get. The launch screen, Settings ("Avadhan 0.6.0") and About show it |
| 2026-12-16 | Version 0.6.1, Android version code 6 | User decision: bump and install on the iQOO. The end of a session now says "Points and levels show how much you play. Your score in each game shows how well." instead of saying your skills on Profile change only through assessments, which stopped being true once every play had a score. The launch screen, Settings ("Avadhan 0.6.1") and About show it |
| 2026-12-16 | Home, Which games? and Profile (round 10) | User decisions on the 16 Dec Home feedback ("Bars", "Main skill", "Build all six"). Home: a level bar at the top ("Level 5", "374 XP to level 6") instead of the Level and XP line at the bottom, and a This week card with one bar a day, Monday to Sunday, each the average score of the games played that day (each game counted once, with its own average for the day); today's bar is bright, with its score in the corner. Start session opens a Which games? step with the last choice selected: Auto lists the games it picked with their places (warm-up, main game, cool-down), Choose games opens the Choose games page, whose Done starts the session; the line about an assessment part and the line when the picked games need a longer session moved there, and back goes Home with the check-in answers kept. Each game's picture takes its skill group's colour everywhere. Profile: one row per game, named after its main skill, with "Also trains ..." for the others, showing the score now (the average of the last 3 plays) and the starting point's score (the first assessment), out of 1000, the same numbers as Reports |
| 2026-12-16 | Version 0.7.0, Android version code 7 | User decision: bump after round 10 (Home's level bar and This week; the Which games? step after Start session; game pictures in their group's colour; Profile one row per game with scores). The launch screen, Settings ("Avadhan 0.7.0") and About show it |
| 2026-12-16 | Home: the Games card in teal | User decision on the 16 Dec feedback (option A of two drawn, "Teal card"): the Games card under Start session was the same dark colour as the page and the other cards, so it faded into them. It now has a dark teal fill and a teal border, like a selected choice, with its line in light teal and its arrow in the accent colour; the other cards stay as they are. Its line wraps on a phone and ran over the card's edge; the row now grows to fit its text ("Yes, fix it"). Part of 0.7.0, which was not on a phone yet |
| 2026-12-16 | Version 1.0.0, Android version code 8, tag v1.0.0 | User decision: "before starting v2, tag the game, bump the version to 1.0.0 and then commit it". 1.0.0 marks the end of v1: all six v1 phases, rounds 7 to 10 and the teal Games card. The launch screen, Settings ("Avadhan 1.0.0") and About show it. Not on a phone yet and not published. Left from v1 for later: the Reduce motion and Left-handed layout switches in Settings don't change anything yet; no sounds; Dual N-Back has one presentation |
| 2026-12-17 | v2 list replaced (section 9): 11 items in build order, then Later; the risk game dropped | User decision ("Freeze it", 17 Dec) after going through the list item by item in chat. Items had to be possible (code only, offline, testable) and useful in everyday life: holding on to an idea until it is needed, and following a new topic in talk or reading. Items 7 to 10 are extra memory games the user asked for after a look at other apps (working names, own designs, not copies); item 11, Breathe, is the user's idea, as a fifth tab. 11.2 Risk, 11.6 Probabilistic and pattern 5.13 move from v2 to cut with the risk game (section 4 and the foundation table updated; the summary now says about 16 v2 skills); 11.7 stays partly covered by Choice Reaction. Prospective memory (1.1.3.4), grids coming back days later, reasoning, planning, estimation, word games and the engine items stay in v2 under Later. The estimate of about 10 weeks gives way to a size per item. Nothing is built yet |
| 2026-12-18 | 18 Dec feedback: a clock for each game, one grey word a round in Stroop, the steps back said in Dual N-Back, the game bar fits | User decisions on the 18 Dec feedback ("Yes, build it"). Start session: each game gets its own part of the session's minutes (all 14 games in 20 minutes: about 1 to 2 minutes each; Auto keeps a short warm-up and cool-down; the parts add up to the session's length) and its own countdown at the top right, from its first question (practice too) through its round pages, stopped only while End session? is open. At 0 the game stops at once (the item on screen is dropped unless its answer is stored), its end page comes and waits for a tap, then the next game; rounds go on until then ("Round 2", not "Round 2 of 3"). Before, each game played its planned rounds and no more, so a 20-minute session of 14 games ended after about 12 minutes. Free play from Games, assessment parts and Word Recall have no clock. Stroop Go/No-Go: exactly one grey word in each round of 24 at every level (one in practice, 3 in the 60 answers of the test); grey words are no longer a difficulty step, so Difficulty reached reads lower (71% on the phone's data becomes about 62%). Dual N-Back: when the steps back change, the round page says "Next round: 2 steps back" in a line of its own, and the end page "Now at 2 steps back" when the change came after the last round played. The game bar's pieces get thinner so the bar fits with any number of games (14 picked games made the game screen wider than the phone). Not on a phone yet |
| 2026-12-18 | Version 1.1.0, Android version code 9 | User decision: "bump the version and commit it" (18 Dec), after the 18 Dec feedback round. 1.1.0 holds v2 items 1 and 2 (today's tip on Home, Word Recall) and the 18 Dec feedback (a clock for each game in Start sessions, one grey word a round in Stroop, Dual N-Back saying its steps back, the game bar that fits). The launch screen, Settings ("Avadhan 1.1.0") and About show it. Not tagged, not on a phone yet and not published |
| 2026-12-18 | v2 item 3 built: Pair Review, once a day, with How to play cards | User decisions in chat while designing it (18 Dec: "yes, once a day, and for first time add tutorial as well like done for other games", "Yes, on top", "Build it"). Its own game in the Memory group, opening at level 13; its page is skill 1.1.2.2, named Long-term Memory ("Keeping what you learned for days and weeks"), with its own texts. 60 fixed symbol-word pairs of its own (none of Pair Association's or Word Recall's words), taught in list order. Each play asks the pairs due first (a symbol; the player picks its word from 4, with no timer), then teaches the new pairs, one card each; the first day only teaches. Gaps of 1, 3 and 7 days; right 3 times and the pair is kept and leaves the game. A miss shows the pair again and starts it over: back the next day, then 3 and 7 days again (the list said only that it comes back the next day). Pairs left waiting are all asked at the next play. New pairs a day: 2 to start, one more after a play with all right (up to 5), one fewer after 2 or more wrong (down to 2). Score: the usual play score out of 1000, as in the other games (the list said today's pairs remembered). Once a day: after today's play the Games list and its page say it is done for today and back tomorrow, with a grey Done in place of Play. The first time, 4 How to play cards as in the other games (no Skip; later from How to play, with Skip); the first day goes cards, rules page, 2 new pairs, end page. In Auto, a Start session plays it right after Word Recall's words on days with pairs due (and on its first day), with no clock: its time is on top of the minutes picked. Choose games does not add it; it can always be played from Games. Ending before its end page saves nothing of it, so it can be played again that day. No assessment: its first scored play is its starting point. Not on a phone yet; its symbols still need a look on the phone |
| 2026-12-18 | Version 1.2.0, Android version code 10 | User decision: "Yes, commit and bump" (18 Dec), after v2 item 3 was built. 1.2.0 adds Pair Review (v2 item 3) to 1.1.0. The launch screen, Settings ("Avadhan 1.2.0") and About show it. Not tagged, not on a phone yet and not published |
| 2026-12-19 | Version 1.3.0, Android version code 11 | Listening (v2 item 4) opens at level 14. The phone reads a message once. Three correct answers add a sentence and two or more misses remove one. Each play begins with a practice message. |
| 2026-12-19 | V2 item 5 built, Reading at level 15 | Reuses Listening messages as text. Done hides the passage. Two practice questions and three scored questions per message. Reading has separate progress under Verbal Memory. |
| 2026-12-19 | Version 1.4.0, Android version code 12 | Reading opens at level 15 and tracks progress separately from Listening. |
| 2026-12-19 | V2 item 11 built, Breathe | Approved mockup. Box and Sigh in a dedicated tab before Settings. Each person has their own settings and weekly history. No score, XP or levels. |
| 2026-12-19 | Version 1.5.0, Android version code 13 | Breathe adds Box and Sigh guides and weekly totals in Profile. |
| 2026-12-20 | V2 item 6 built, Levels and rewards | Approved revised mockup. XP to advance by current level is 500 at 1–4, 750 at 5–9, 1,000 at 10–19, 1,500 at 20–34, 2,000 at 35–49 and 2,500 from 50. Existing players keep their level, progress percentage, lifetime XP and unlocked games. Home, Profile and Who's playing show the title, level and distinctive frame. Profile offers a local photo and previews the next reward. The session summary celebrates the newest frame. Legend at 60 is the last frame. Levels continue and all ten achievements stay the same. |
| 2026-12-20 | Version 1.6.0, Android version code 14 | Players can add profile photos and earn rank frames. Levels advance more slowly while existing players keep their progress. |
| 2026-12-20 | V2 item 7 built, Names and Faces at level 16 | Twelve illustrated portraits with fresh name and fact assignments. Four names, then names and facts for four, six or eight people. Two consecutive complete rounds at 80% or higher move up one stage, below 50% moves down one. Each question counts equally. The first play sets the starting score. |
| 2026-12-20 | Version 1.7.0, Android version code 15 | Names and Faces opens at level 16. |
| 2026-12-20 | V2 item 8 built, Flip and Match at level 17 | Find 3, 6, 8 or 10 fruit pairs. Score equals 1,000 times pairs divided by turns across completed boards. A board at 80% or above moves up one stage, below 50% moves down one. Unfinished boards do not count. |
| 2026-12-20 | Version 1.8.0, Android version code 16 | Flip and Match opens at level 17. |

### V2 completion implementation note

The remaining V2 implementation uses the defaults and boundaries recorded in design/V2_COMPLETION.md and design/V2_AUDIT.md. Seven additional games are registered, together with weekly Reports, achievement history, response-layout accessibility, content validation and SQLite recovery storage. The frozen GDD is unchanged. V3, phone installation and manual device review remain deferred.
