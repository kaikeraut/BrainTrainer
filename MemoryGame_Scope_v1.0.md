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
| 11 Decision making | 11.7 Time-pressure partly via Choice Reaction | 11.2 Risk, 11.6 Probabilistic, 11.7 Time-pressure | - | v2 |
| 12 Problem solving | - | 12.6 Planning and execution (with 1.5.3) | 12.10 Complex problem solving | v2 then v3 |

**Summary:** v1 trains and assesses 16 leaf skills, measures 2 as overlay, uses 2 as context. v2 adds about 18 skills. v3 adds about 4 skills plus platform features.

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
| 5 Task patterns | 9 of 16: 5.1, 5.2, 5.3, 5.4, 5.5, 5.6, 5.7, 5.8, 5.12 | 5.9 v2, 5.10 v2, 5.11 v2, 5.13 v2, 5.14 v2, 5.16 v3, 5.15 cut |
| 6 Task specification | Full | - |
| 7 Player model | Profile, ability profile, skill history, strengths/weaknesses, difficulty history, long-term progress | 7.6 learning progress (basic), 7.7 preferences (basic), 7.8 rules (basic) |
| 8 Feedback | Immediate, performance, progress, streaks, motivation-safe | 8.2 delayed and 8.3 corrective (v2), 8.8 challenge/achievement (basic) |
| 9 Progression | Player and skill progression, basic unlocks, milestones, rewards | 9.7 competition (v3), 9.8 long-term goals (v2) |
| 10 Content library | Task library, domain mapping, difficulty, training and assessment variants, tags, rotation | 10.8 age/ability adaptation (v3), 10.10 expansion pipeline (v2) |
| 11 Data and analytics | Trial, session, task performance, skill data, assessment history, trend, error analysis, basic effectiveness, basic reports | 11.8 retention analysis (v2), 11.10 full reports (v2) |
| 12 UX and accessibility | Onboarding, controls, visual accessibility, difficulty comfort, device adaptation | 12.4 auditory and 12.6 cognitive accessibility (v2), 12.5 motor (v3), 12.7 localization (v3), 12.8 age-appropriate (v3) |

**Platform decisions for v1**: Godot 4, GDScript, Android first (portrait, touch); the same build runs on desktop in a portrait window for development and review. Local-only storage (JSON Lines files plus a state file; the SQLite schema in design/05 is the documented equivalent and a v2 backend), no accounts, no network. Privacy is satisfied by never leaving the device.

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

Rule: new tasks on the v1 engine. Estimated about 10 weeks. Order is priority order.

1. **Spaced retrieval across sessions** - 1.1.2.2, 1.1.2.4, 1.1.1.3.1, 1.1.1.3.2, foundation 11.8. Items learned in Pair Association and Grid Recall are re-tested at growing intervals. Strongest memory claim the product can make.
2. **Reasoning expansion** - 1.4.1, 1.4.4, 1.4.6, 1.4.10, 1.4.11. Closes the largest v1 gap.
3. **Planning** - 1.5.3, 12.6, pattern 5.9. Tower-style task.
4. **Prospective memory** - 1.1.3.4. A deferred intention inside a session.
5. **Decision making** - 11.2, 11.6, 11.7, pattern 5.13. Risk-taking task.
6. **Numerical estimation and patterns** - 1.9.4, 1.9.6.
7. **Audio stimulus layer** - then 1.1.4.3 verbal/auditory memory and 1.3.3.2 auditory speed.
8. **Language** - 1.7 verbal fluency and vocabulary, single language, pattern 5.14.
9. **Metacognition strategies** - 10.5, 10.6. Offer a strategy hint; measure adoption.
10. **Engine depth** - 8.2 delayed and 8.3 corrective feedback, 7.8 personalization rules, 9.8 long-term goals, 10.10 content expansion pipeline, 11.10 full reports, pattern 5.10 prediction, 5.11 problem solving, 12.4 and 12.6 accessibility.

---

## 10. v3 scope

Rule: needs new infrastructure, but completable by coding alone. Anything that requires licensed assets, data agreements, user volume, or external studies is cut.

**Kept in v3**

- The Last Tank as a scored training mode - 7.3, 7.6, 7.8, pattern 5.16.
- Cloud accounts and sync - profile survives across devices. Pure code plus hosting.
- Optional competition and leaderboards - 9.7. Depends on accounts.
- Localization framework - 12.7. The framework is code; translations are supplied later.
- Age and ability adaptation - 10.8, 12.8.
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
