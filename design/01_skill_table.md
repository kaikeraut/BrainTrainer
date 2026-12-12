# 01 - Canonical Skill Table

Generated from the frozen GDD by `tools/gen_skill_table.py`. Do not edit by hand; change the decision tables in the script and regenerate. Machine-readable copy: `data/skills.json`.

## Status legend

| Status | Meaning | Count |
|---|---|---|
| v1 | Trained and assessed in v1 | 27 |
| v1-measure | Measured in v1 as part of other tasks, not a target | 5 |
| v1-overlay | Measured in v1 by the per-trial confidence overlay | 3 |
| v1-context | Session check-in context only, never scored | 2 |
| v2 | Planned for v2 | 27 |
| v3 | Planned for v3 (coding only) | 4 |
| deferred | Not planned; eligible for a later version | 66 |
| cut | Cut: needs non-code assets, agreements or user volume | 22 |
| never | Never a trained skill by design | 32 |
| alias | Duplicate of a canonical ID; tasks must tag the canonical ID | 18 |
| group | Grouping heading, not a skill | 30 |

## Rules

- Every TaskSpec tags skills by **canonical ID** only. An alias ID is rejected by the validator.
- A `group` row is a heading in the GDD and is never tagged.
- Changing a status is a scope change and must be logged in `MemoryGame_Scope_v1.0.md`.


## 1. Cognition

| ID | Name | Status | Canonical | v1 tasks | Note |
|---|---|---|---|---|---|
| 1.1 | Memory | group |  |  |  |
| 1.2 | Attention | group |  |  |  |
| 1.3 | Processing Speed | group |  |  |  |
| 1.4 | Reasoning | group |  |  |  |
| 1.5 | Executive Function | group |  |  |  |
| 1.6 | Perception | group |  |  | Exercised by Flanker Search and Symbol Coding, not scored |
| 1.7 | Language | group |  |  | Single language in v2; localization framework is v3 |
| 1.8 | Visuospatial Ability | group |  |  |  |
| 1.9 | Numerical Ability | group |  |  |  |
| 1.1.1 | Memory Systems | group |  |  |  |
| 1.1.1.1 | Short-Term Memory | v1 |  | spatial_span (secondary), grid_recall (secondary) |  |
| 1.1.1.2 | Working Memory | v1 |  | dual_nback (primary) |  |
| 1.1.1.3 | Long-Term Memory | v2 |  |  |  |
| 1.1.1.3.1 | Episodic Memory | v2 |  |  |  |
| 1.1.1.3.2 | Semantic Memory | v2 |  |  |  |
| 1.1.1.3.3 | Procedural Memory | v2 |  |  |  |
| 1.1.2 | Memory Processes | group |  |  |  |
| 1.1.2.1 | Encoding | v1-measure |  |  |  |
| 1.1.2.2 | Storage / Retention | v2 |  |  |  |
| 1.1.2.3 | Retrieval | v1-measure |  |  |  |
| 1.1.2.4 | Forgetting | v2 |  |  |  |
| 1.1.3 | Memory Abilities | group |  |  |  |
| 1.1.3.1 | Associative Memory | v1 |  | pair_association (primary), symbol_coding (secondary) |  |
| 1.1.3.2 | Recognition | v1-measure |  | pair_association (secondary) |  |
| 1.1.3.3 | Recall | v1-measure |  |  |  |
| 1.1.3.4 | Prospective Memory | v2 |  |  |  |
| 1.1.3.5 | Contextual Memory | deferred |  |  |  |
| 1.1.3.6 | Source Memory | deferred |  |  |  |
| 1.1.4 | Information Modalities | group |  |  |  |
| 1.1.4.1 | Visual Memory | v1 |  | grid_recall (primary) |  |
| 1.1.4.2 | Spatial Memory | v1 |  | spatial_span (primary) |  |
| 1.1.4.3 | Verbal / Auditory Memory | v2 |  |  |  |
| 1.1.4.4 | Numerical Memory | deferred |  |  |  |
| 1.1.4.5 | Multimodal Memory | deferred |  |  |  |
| 1.2.1 | Sustained Attention | v1 |  | vigilance_stream (primary), choice_reaction (secondary) |  |
| 1.2.2 | Selective Attention | v1 |  | flanker_search (primary), stroop_gonogo (secondary) |  |
| 1.2.3 | Divided Attention | v1 |  | dual_nback (secondary), dual_task_mode (primary) |  |
| 1.2.4 | Alternating Attention | v1 |  | rule_switch (secondary) |  |
| 1.2.5 | Focused Attention | alias | 1.2.2 |  | Overlaps selective attention |
| 1.2.6 | Spatial Attention | deferred |  |  |  |
| 1.2.7 | Vigilance | v1 |  | vigilance_stream (primary) |  |
| 1.3.1 | Core Processing Speed | group |  |  |  |
| 1.3.1.1 | Perceptual Speed | v1 |  | flanker_search (secondary), symbol_coding (primary) |  |
| 1.3.1.2 | Information Comparison Speed | deferred |  |  |  |
| 1.3.1.3 | Cognitive Processing Speed | deferred |  |  |  |
| 1.3.1.4 | Decision Speed | v1 |  | choice_reaction (primary) |  |
| 1.3.2 | Response Speed | group |  |  |  |
| 1.3.2.1 | Reaction Time | v1 |  | choice_reaction (primary) |  |
| 1.3.3 | Task-Specific Processing Speed | group |  |  |  |
| 1.3.3.1 | Visual Processing Speed | deferred |  |  |  |
| 1.3.3.2 | Auditory Processing Speed | v2 |  |  |  |
| 1.3.3.3 | Reading Speed | deferred |  |  |  |
| 1.3.3.4 | Mental Calculation Speed | v1 |  | number_sprint (secondary) |  |
| 1.4.1 | Deductive Reasoning | v2 |  |  |  |
| 1.4.2 | Inductive Reasoning | v1 |  | matrix_completion (primary) |  |
| 1.4.3 | Abductive Reasoning | deferred |  |  |  |
| 1.4.4 | Analogical Reasoning | v2 |  |  |  |
| 1.4.5 | Abstract Reasoning | deferred |  |  |  |
| 1.4.6 | Logical Reasoning | v2 |  |  |  |
| 1.4.7 | Pattern Recognition & Pattern Reasoning | v1 |  | matrix_completion (primary) |  |
| 1.4.8 | Spatial Reasoning | alias | 1.8.3 |  |  |
| 1.4.9 | Causal Reasoning | deferred |  |  |  |
| 1.4.10 | Probabilistic Reasoning | v2 |  |  |  |
| 1.4.11 | Quantitative Reasoning | v2 |  |  |  |
| 1.5.1 | Inhibitory Control | v1 |  | stroop_gonogo (primary) |  |
| 1.5.1.1 | Response Inhibition | v1 |  | vigilance_stream (secondary), stroop_gonogo (primary) |  |
| 1.5.1.2 | Conflict Inhibition | v1 |  | stroop_gonogo (primary) |  |
| 1.5.2 | Cognitive Flexibility | v1 |  | rule_switch (primary) |  |
| 1.5.3 | Planning | v2 |  |  |  |
| 1.5.4 | Task Switching | v1 |  | rule_switch (primary) |  |
| 1.5.5 | Working Memory Control | v1 |  | dual_nback (secondary) |  |
| 1.5.6 | Goal Management | deferred |  |  |  |
| 1.5.7 | Task Management | deferred |  |  |  |
| 1.5.8 | Self-Monitoring | alias | 10.1 |  |  |
| 1.5.9 | Reward Control / Delay of Gratification | alias | 6.5 |  |  |
| 1.6.1 | Visual Perception | group |  |  |  |
| 1.6.1.1 | Visual Discrimination | deferred |  |  |  |
| 1.6.1.2 | Form / Shape Perception | deferred |  |  |  |
| 1.6.1.3 | Figure-Ground Perception | deferred |  |  |  |
| 1.6.1.4 | Perceptual Organization | deferred |  |  |  |
| 1.6.1.5 | Perceptual Constancy | deferred |  |  |  |
| 1.6.1.6 | Color Discrimination | deferred |  |  |  |
| 1.6.1.7 | Orientation Perception | deferred |  |  |  |
| 1.6.2 | Auditory Perception | group |  |  |  |
| 1.6.2.1 | Auditory Discrimination | deferred |  |  |  |
| 1.6.3 | Spatial Perception | deferred |  |  |  |
| 1.6.4 | Temporal Perception | deferred |  |  |  |
| 1.6.5 | Pattern Perception | deferred |  |  |  |
| 1.6.6 | Depth & Distance Perception | deferred |  |  |  |
| 1.6.7 | Motion Perception | deferred |  |  |  |
| 1.6.8 | Multisensory Perception | deferred |  |  |  |
| 1.7.1 | Vocabulary | v2 |  |  |  |
| 1.7.2 | Word Retrieval | v2 |  |  |  |
| 1.7.3 | Reading | deferred |  |  |  |
| 1.7.4 | Reading Comprehension | deferred |  |  |  |
| 1.7.5 | Verbal Reasoning | deferred |  |  |  |
| 1.7.6 | Grammar & Syntax | deferred |  |  |  |
| 1.7.7 | Verbal Fluency | v2 |  |  |  |
| 1.7.8 | Semantic Processing | deferred |  |  |  |
| 1.7.9 | Phonological Processing | deferred |  |  |  |
| 1.7.10 | Verbal Expression | deferred |  |  |  |
| 1.8.1 | Spatial Orientation | deferred |  |  |  |
| 1.8.2 | Spatial Relationships | deferred |  |  |  |
| 1.8.3 | Mental Rotation | v1 |  | mental_rotation (primary) |  |
| 1.8.4 | Spatial Visualization | v1 |  | mental_rotation (secondary) |  |
| 1.8.5 | Spatial Memory | alias | 1.1.4.2 |  |  |
| 1.8.6 | Distance & Size Estimation | deferred |  |  |  |
| 1.8.7 | Direction & Navigation | deferred |  |  |  |
| 1.8.8 | Visual-Spatial Construction | deferred |  |  |  |
| 1.9.1 | Number Sense | deferred |  |  |  |
| 1.9.2 | Numerical Comparison | v1 |  | number_sprint (primary) |  |
| 1.9.3 | Mental Arithmetic | v1 |  | number_sprint (primary) |  |
| 1.9.4 | Estimation | v2 |  |  |  |
| 1.9.5 | Arithmetic Fluency | v1 |  | number_sprint (secondary) |  |
| 1.9.6 | Numerical Patterns | v2 |  |  |  |
| 1.9.7 | Quantitative Relationships | deferred |  |  |  |
| 1.9.8 | Mathematical Problem Solving | deferred |  |  |  |

## 2. Learning

| ID | Name | Status | Canonical | v1 tasks | Note |
|---|---|---|---|---|---|
| 2.1 | Learning Acquisition | never |  |  |  |
| 2.2 | Skill Learning | never |  |  |  |
| 2.3 | Concept Learning | never |  |  |  |
| 2.4 | Associative Learning | never |  |  |  |
| 2.5 | Statistical Learning | never |  |  |  |
| 2.6 | Implicit Learning | never |  |  |  |
| 2.7 | Explicit Learning | never |  |  |  |
| 2.8 | Transfer of Learning | cut |  |  | Needs users and a study design |
| 2.9 | Learning Adaptability | never |  |  |  |
| 2.10 | Feedback-Based Learning | never |  |  |  |

## 3. Creativity

| ID | Name | Status | Canonical | v1 tasks | Note |
|---|---|---|---|---|---|
| 3.1 | Idea Generation | group |  |  |  |
| 3.1.1 | Fluency | cut |  |  |  |
| 3.1.2 | Flexibility | cut |  |  |  |
| 3.1.3 | Originality | cut |  |  |  |
| 3.2 | Associative Thinking | cut |  |  |  |
| 3.3 | Divergent Thinking | cut |  |  |  |
| 3.4 | Convergent Creative Thinking | cut |  |  |  |
| 3.5 | Creative Problem Solving | cut |  |  |  |
| 3.6 | Imagination & Mental Simulation | cut |  |  |  |
| 3.7 | Perspective Shifting | cut |  |  |  |
| 3.8 | Analogical & Metaphorical Thinking | cut |  |  |  |
| 3.9 | Creative Expression | cut |  |  |  |

## 4. Emotion / Affective Function

| ID | Name | Status | Canonical | v1 tasks | Note |
|---|---|---|---|---|---|
| 4.1 | Emotion Recognition | cut |  |  | Needs licensed face stimulus sets |
| 4.2 | Emotion Understanding | never |  |  |  |
| 4.3 | Emotional Regulation | never |  |  |  |
| 4.4 | Emotional Awareness | never |  |  |  |
| 4.5 | Emotional Control | never |  |  |  |
| 4.6 | Stress Regulation | never |  |  |  |
| 4.7 | Mood & Affect | v1-context |  |  | Session check-in rating only |
| 4.8 | Reward & Pleasure Processing | never |  |  |  |
| 4.9 | Emotional Resilience | never |  |  |  |

## 5. Social Cognition

| ID | Name | Status | Canonical | v1 tasks | Note |
|---|---|---|---|---|---|
| 5.1 | Social Perception | cut |  |  |  |
| 5.2 | Emotion Recognition in Others | alias | 4.1 |  |  |
| 5.3 | Perspective Taking | cut |  |  |  |
| 5.4 | Theory of Mind | cut |  |  |  |
| 5.5 | Social Reasoning | cut |  |  |  |
| 5.6 | Social Decision Making | cut |  |  |  |
| 5.7 | Empathy | cut |  |  |  |
| 5.8 | Social Attention | cut |  |  |  |
| 5.9 | Understanding Social Norms | cut |  |  |  |
| 5.10 | Social Problem Solving | cut |  |  |  |

## 6. Motivation

| ID | Name | Status | Canonical | v1 tasks | Note |
|---|---|---|---|---|---|
| 6.1 | Goal Setting | never |  |  |  |
| 6.2 | Goal Persistence | never |  |  |  |
| 6.3 | Effort Regulation | never |  |  |  |
| 6.4 | Reward Sensitivity | never |  |  |  |
| 6.5 | Delay of Gratification | never |  |  |  |
| 6.6 | Intrinsic Motivation | never |  |  |  |
| 6.7 | Extrinsic Motivation | never |  |  |  |
| 6.8 | Achievement Motivation | never |  |  |  |
| 6.9 | Motivation Under Difficulty | never |  |  |  |
| 6.10 | Self-Initiation | never |  |  |  |

## 7. Motor / Psychomotor Function

| ID | Name | Status | Canonical | v1 tasks | Note |
|---|---|---|---|---|---|
| 7.1 | Motor Speed | deferred |  |  |  |
| 7.2 | Reaction & Response | deferred |  |  |  |
| 7.3 | Hand-Eye Coordination | v3 |  |  |  |
| 7.4 | Fine Motor Control | deferred |  |  |  |
| 7.5 | Motor Accuracy | deferred |  |  |  |
| 7.6 | Motor Planning & Sequencing | v3 |  |  |  |
| 7.7 | Bilateral Coordination | deferred |  |  |  |
| 7.8 | Visuomotor Integration | v3 |  |  |  |
| 7.9 | Timing & Rhythm | deferred |  |  |  |
| 7.10 | Motor Adaptability | deferred |  |  |  |

## 8. Perception

| ID | Name | Status | Canonical | v1 tasks | Note |
|---|---|---|---|---|---|
| 8.1 | Visual Perception | alias | 1.6.1 |  |  |
| 8.2 | Auditory Perception | alias | 1.6.2 |  |  |
| 8.3 | Tactile / Somatosensory Perception | alias |  |  |  |
| 8.4 | Spatial Perception | alias | 1.6.3 |  |  |
| 8.5 | Temporal Perception | alias | 1.6.4 |  |  |
| 8.6 | Motion Perception | alias | 1.6.7 |  |  |
| 8.7 | Depth & Distance Perception | alias | 1.6.6 |  |  |
| 8.8 | Multisensory Integration | alias | 1.6.8 |  |  |
| 8.9 | Sensory Discrimination | alias |  |  |  |

## 9. Consciousness / Awareness

| ID | Name | Status | Canonical | v1 tasks | Note |
|---|---|---|---|---|---|
| 9.1 | Wakefulness & Alertness | v1-context |  |  | Session check-in rating only |
| 9.2 | Self-Awareness | never |  |  |  |
| 9.3 | Environmental Awareness | never |  |  |  |
| 9.4 | Interoceptive Awareness | never |  |  |  |
| 9.5 | Metacognitive Awareness | alias | 10.1 |  |  |
| 9.6 | Temporal Awareness | never |  |  |  |
| 9.7 | Situational Awareness | never |  |  |  |
| 9.8 | Conscious State Monitoring | never |  |  |  |

## 10. Metacognition

| ID | Name | Status | Canonical | v1 tasks | Note |
|---|---|---|---|---|---|
| 10.1 | Self-Monitoring | v1-overlay |  | confidence_overlay (secondary) |  |
| 10.2 | Self-Assessment | deferred |  |  |  |
| 10.3 | Confidence Calibration | v1-overlay |  | confidence_overlay (primary) |  |
| 10.4 | Error Awareness | v1-overlay |  | confidence_overlay (primary) |  |
| 10.5 | Strategy Selection | v2 |  |  |  |
| 10.6 | Strategy Evaluation | v2 |  |  |  |
| 10.7 | Learning Awareness | deferred |  |  |  |
| 10.8 | Knowledge Awareness | deferred |  |  |  |
| 10.9 | Self-Regulation | deferred |  |  |  |

## 11. Decision Making

| ID | Name | Status | Canonical | v1 tasks | Note |
|---|---|---|---|---|---|
| 11.1 | Choice Evaluation | deferred |  |  |  |
| 11.2 | Risk Assessment | v2 |  |  |  |
| 11.3 | Reward Evaluation | deferred |  |  |  |
| 11.4 | Cost-Benefit Analysis | deferred |  |  |  |
| 11.5 | Uncertainty Management | deferred |  |  |  |
| 11.6 | Probabilistic Decision Making | v2 |  |  |  |
| 11.7 | Time-Pressure Decision Making | v1-measure |  | choice_reaction (secondary) | Partly measured by Choice Reaction |
| 11.8 | Inhibitory Decision Making | deferred |  |  |  |
| 11.9 | Sequential Decision Making | deferred |  |  |  |
| 11.10 | Adaptive Decision Making | deferred |  |  |  |

## 12. Problem Solving

| ID | Name | Status | Canonical | v1 tasks | Note |
|---|---|---|---|---|---|
| 12.1 | Problem Identification | deferred |  |  |  |
| 12.2 | Problem Representation | deferred |  |  |  |
| 12.3 | Goal Definition | v2 |  |  |  |
| 12.4 | Strategy Generation | v2 |  |  |  |
| 12.5 | Strategy Selection | alias | 10.5 |  |  |
| 12.6 | Planning & Execution | v2 |  |  |  |
| 12.7 | Monitoring & Adjustment | deferred |  |  |  |
| 12.8 | Insight & Restructuring | deferred |  |  |  |
| 12.9 | Trial-and-Error Problem Solving | deferred |  |  |  |
| 12.10 | Complex Problem Solving | v3 |  |  |  |

## Umbrella-level notes

- **1. Cognition** - status group.
- **2. Learning** - status group. Measured as learning curves and transfer, never a task target
- **3. Creativity** - status group. Open-ended output needs an external LLM judge
- **4. Emotion / Affective Function** - status group.
- **5. Social Cognition** - status group. Needs licensed face and scene stimulus sets
- **6. Motivation** - status group. Product motivation layer is a feature, never a score (frozen principle)
- **7. Motor / Psychomotor Function** - status group.
- **8. Perception** - status alias.
- **9. Consciousness / Awareness** - status group.
- **10. Metacognition** - status group.
- **11. Decision Making** - status group.
- **12. Problem Solving** - status group.
