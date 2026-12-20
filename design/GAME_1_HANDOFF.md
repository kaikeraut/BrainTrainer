# Game 1 handoff

## Approved implementation

The user approved the 24-picture artwork and playable Game 1 mockup, then authorized implementation of Find a Shown Picture and kept Game 2 on hold. The approved review is `find-a-shown-picture.html`. Game 1 now uses `presentations/shown_picture.tscn` and the 24 illustrations in `ui/shown_picture/`. The shared draft presentation remains the Game 2 presentation. The notes below describe the state before that approval.

## Current instruction

The user has paused implementation because the delivered games deviated from the mockups. Focus on Game 1 first. The user has now answered the 16 numbered review questions; these decisions are recorded below using the same numbering. The follow-up answer 2A confirms memorization-expiry scoring; all numbered review questions are resolved. Implementation remains paused.

Do not treat prior implementation, passing tests, or earlier assistant recommendations as approval of unresolved behavior. After agreement, update the interactive mockup for review before implementation. Leave Game 2 on hold.

## Repository status

- Workspace is E:/CHATGPT/MobileApps/BrainTrainer.
- Branch is avadhan-0.2.0.
- HEAD is eeaeec6, Release Avadhan 1.8.0 with Flip and Match (Android version code 16).
- Version remains 1.8.0.
- Both new memory games and later fixes are uncommitted. No release or phone installation was performed for them.
- Preserve the unrelated untracked REVIEW_2026-12-14.md.
- Existing modified files include data/howto_cards.json, data/tips.json, engine/player_profile.gd, engine/scorers/choice_scorer.gd, engine/session_planner.gd, engine/skill_view.gd, tasks/manifest.json, tests/howto_test.gd, tests/pair_review_test.gd, tests/planner_test.gd, tests/ui_smoke_test.gd, tests/word_recall_test.gd, tools/run_tests.ps1, ui/kit/game_tile.gd, ui/profile.gd and ui/session.gd.
- New files include engine/generators/visual_memory_shown.gd, engine/generators/visual_memory_missing.gd, presentations/memory_choice.gd and .tscn, tasks/shown_picture.json, tasks/missing_picture.json, tests/visual_memory_test.gd and .tscn, tests/memory_stages.gd, tests/memory_clock.gd and .tscn, their generated .uid files and ui/memory/ assets.

## Why implementation is paused

The assistant combined the games into tabs despite the user requesting separate games. A later preview separated their placements, but was only a limited launch/rules preview.

The implementation did not reproduce the approved picture-based visual design. It initially reused fruit artwork for different IDs and later substituted colored shapes without approval. The user rejected this deviation.

The user also found that games did not last a minute and remembered pictures remained visible during answers. Later patches hide the memory row and set a 60-second session clock for these two game IDs. The user still reported that the timer was not visible. Treat visible timers and visual fidelity as unresolved acceptance criteria.

The current code is a draft requiring review, not an approved completed implementation.

## Game 1 requirements established in conversation

- Separate game with its own Games placement, rules and launch action. No shared game-selection tabs.
- Confirmed name is Find a Shown Picture.
- Show a set of pictures, hide them, shuffle, then reveal the answer grid.
- The remembered set must not remain visible while answering.
- Preserve the approved dark appearance and illustrated pictures. Colored shapes were not approved.
- Select all remembered pictures to complete a question correctly, not just one.
- Fill remaining tiles with unique unfamiliar pictures. No duplicate pictures within an answer grid.
- Three consecutive correct answers increase difficulty by one stage.
- Three consecutive wrong answers decrease difficulty by one stage. They do not end the game. Count outcomes per question, not per individual picture tap.
- Memorization ends with a Ready button, with a 15-second idle limit. At that limit, automatically reveal the answer grid and mark the question wrong. The wrong result is final; subsequent answering is practice only, with no additional scoring or streak changes.
- The answer countdown starts after the shuffled grid is fully revealed.
- Memorization counts toward the overall minute.
- Use the approved illustrated picture style, expanded to 24 distinct pictures.
- Each question has a visible 15-second countdown.
- Each game lasts one minute, including when selected in a session.
- The 24-tile layout is confirmed as six rows and four columns in portrait.

| Stage | Pictures shown | Answer tiles | Rows × columns |
|---|---|---|---|
| 1 | 2 | 4 | 2 × 2 |
| 2 | 3 | 9 | 3 × 3 |
| 3 | 4 | 9 | 3 × 3 |
| 4 | 5 | 9 | 3 × 3 |
| 5 | 6 | 16 | 4 × 4 |
| 6 | 7 | 16 | 4 × 4 |
| 7 | 8 | 16 | 4 × 4 |
| 8 | 9 | 24 | 6 × 4 |
| 9 | 10 | 24 | 6 × 4 |

The user explicitly rejected the previous any-one-picture interpretation: every remembered picture must be selected. The current implementation does not meet this requirement.

## Numbered review decisions

Keep these numbers stable for follow-up replies.

1. **Selection — A approved.** Correct taps stay selected. Selecting all remembered pictures automatically completes the question. The first unfamiliar-picture tap ends it as one wrong question. No Submit button or partial question credit.
2. **Memorization expiry — A with amendment.** User response: "A and mark the as wrong". Automatically reveal the answer grid after 15 seconds without Ready and start a separate 15-second answer timer, while marking the question wrong. Do not silently drop either part of this instruction. Follow-up 2A approved: the wrong result is final. Subsequent answering is practice only, with no additional scoring or streak changes. Retain that wrong result if overall time expires.
3. **Difficulty — approved.** Three consecutive correct questions increase the stage; three consecutive wrong questions decrease it. Correct resets the wrong streak and vice versa. Reset both streaks at each three-question threshold, including at stage boundaries. Clamp stage to 1–9.
4. **Overall minute — A approved.** Memorization, shuffle, answering and feedback count. Start at the first picture display; exclude rules reading.
5. **Portrait board — approved.** Use six rows by four columns for 24 tiles.
6. **Timers — approved with consistency requirement.** Persistent Game 1:00 timer, separate Memorize 0:15 / Answer 0:15 timer with countdown bar, and selected-target progress such as 2/4. User adds that this should match the other game as well. Review timer styling against existing games in the mockup; this does not authorize resuming Game 2 implementation.
7. **Feedback — A approved.** Briefly highlight all correct targets, mark any wrong tap, then automatically continue.
8. **Results — A approved.** Correct questions, wrong questions, timeouts included within wrong questions, and highest stage reached. No points for now.
9. **Unlock — level 10.** User explicitly supplied 10; this replaces the draft level-18 choice for Game 1.
10. **Starting stage — A approved.** Stage 1 on first play, then remember the last stage. Reset streaks each game.
11. **Expiry — approved.** An answer timeout counts as one wrong question and affects the wrong streak. Overall expiry immediately stops input and discards the unfinished question while retaining completed results. If both timers expire together, overall expiry takes priority. Exception confirmed by 2A: retain the wrong result already recorded at memorization expiry, even if its practice phase is unfinished. A practice answer timeout must not count a second wrong question.
12. **Picture reuse — approved.** Pictures may recur across questions. Unfamiliar means absent from the current memorized set. No duplicate pictures within one answer grid.
13. **Pause/background — A approved.** Freeze both timers and hide all pictures until resumed.
14. **Shuffle — B approved.** Hide memorized pictures, show a brief transition, then reveal the randomized answer grid.
15. **Artwork review — A approved.** Review all 24 illustrated pictures together and the largest board at actual phone size before implementation.
16. **Name — B approved.** Find a Shown Picture.

## Follow-up 2A confirmed

Record exactly one wrong question at memorization expiry, including one timeout and one wrong-streak update. Allow the answer phase as practice with no further scoring or streak changes. Overall expiry retains that already-recorded result and stops any remaining practice. A successful practice answer cannot replace the wrong result. All numbered review questions are resolved; artwork and interactive mockup review remain required before implementation.

## Existing implementation and verification limits

- Both tasks use presentations/memory_choice.gd and separate generator/spec IDs.
- Game 1 accepts any remembered picture. Game 2 currently fills spare tiles with repeated remembered pictures and exactly one new picture. Game 2's behavior is on hold.
- Stage adaptation uses the shared engine's consecutive-success/failure mechanism.
- ui/session.gd forces a 60-second limit and disables open-ended replay and round breaks for these IDs.
- The latest presentation uses three seconds of study, then hides memory_row. It has a thin question bar. Overall time depends on the session header.
- Current ui/memory artwork uses 16 colored shapes. SVG text did not appear in the inspected screenshots. This substitution is not approved.
- The user's earlier request to unlock games in Godot added OS.has_feature("editor") or AVADHAN_UNLOCK_ALL=1 to SessionPlanner.is_unlocked. Verify its scope before relying on level-gating test results; the editor binary can also be used for command-line tests.
- Focused visual-memory tests passed after the latest changes. They mostly inject responses and do not establish visual fidelity.
- tests/memory_stages.gd rendered all nine Game 1 stages and six Game 2 stages and saved study/answer images. These capture the presentation directly, outside the full session header, and do not demonstrate visible running timers.
- tests/memory_clock.tscn exercised both games through the free-play session screen without responses. Reported elapsed times were 59.746 and 59.994 seconds. The run ended with resource-cleanup warnings.
- No clean complete full-suite pass exists for the final combined changes. Earlier full runs were interrupted and some test assertions were changed. Do not repeat earlier broad claims of full verification.
- Review tests/planner_test.gd changes. The earlier assistant first excluded challenge slots and then allowed a one-second rounding tolerance to get an assertion passing. Its earlier explanation was not adequately established.

## Reference files

Mockups are local conversation files under C:/Users/binni/.codex/visualizations/2026/12/19/01a28ec2-4a56-7271-9d20-fef140f32dfd/.

- avadhan-whats-new.html was overwritten with the flawed combined two-tab mockup. It is not an approved specification.
- avadhan-whats-new-separate.html shows separate placements and rules with limited gameplay previews.
- avadhan-flip-and-match.html provides the earlier illustrated fruit-game reference.
- MemoryGame_Scope_v1.0.md contains the original V2 #9 concept, which the user subsequently split into two games.
- build/shown_picture-1-study.png through build/shown_picture-9-answer.png contain the latest Game 1 screenshots.
- build/memory-stages.log, build/memory-fix-test.log and build/memory-clock-final.log contain the latest focused verification output.

## Next workflow

Requirements clarification is complete. Do not edit game code yet. Next prepare the 24-picture artwork review and a faithful interactive Game 1 mockup, including the largest board at phone size and timers consistent with the other game, and obtain review.

After mockup approval, implement and test meaningful behavior across all nine stages, including real taps, distinct artwork, hidden memory cues, timeout, stage changes, pause/resume and expiry in each phase. Verify a full minute from both Games and session entry points. Capture actual full-session screenshots with both running timers visible.

Run focused checks while fixing issues and one complete regression run when stable. Keep progress updates concise, retain detailed logs locally, and avoid restarting the full suite unnecessarily.
