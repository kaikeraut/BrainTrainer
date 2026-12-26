# Route Planner

Approved for implementation after the playable phone preview. Unlocks at level 23. Installation is deferred. Other V3 work remains on hold.

## Play
An untimed standalone activity on Games, also reachable from its Profile or Reports page. It is excluded from timed Start sessions so that the session clock never cuts a puzzle short.

Easy uses a four-by-four grid, obstacles and one checkpoint. Medium uses a five-by-five grid and two ordered checkpoints. Advanced uses a six-by-six grid, two ordered checkpoints, a key, a gate and a move budget equal to the shortest solution plus four moves. The key is retained and can open the gate repeatedly. Revisiting a square uses a move.

A breadth-first solver includes position, checkpoint progress and key ownership in its state. Every generated puzzle has a verified solution. The three approved example puzzles are retained as fallbacks.

## Controls and results
Tap adjacent squares to extend a route. Undo removes the latest move and recomputes checkpoint and key progress. Reset clears the route while retaining active planning time and invalid-attempt counts. Submit validates all conditions and the move budget.

Valid completion earns 600 points plus up to 400 for efficiency, using shortest moves divided by moves used. Planning time and invalid attempts are displayed separately. These score points are separate from lifetime XP.

Completed routes are recorded once and award 10 XP. Editing a completed route is practice and cannot duplicate XP, play counts or recorded results. New puzzle starts a new scored puzzle. A shortest-route comparison includes ordered coordinates, including repeated visits.

## Progress and integration
Each profile retains one unfinished or most-recent puzzle per difficulty. Moves save immediately. Active planning time saves periodically and on focus loss or leaving. Time pauses while the application is in the background.

All three difficulty choices remain available as in the approved preview. Two successful puzzles at a difficulty suggest the next stage when New puzzle is selected. Three unsuccessful submissions offer an easier puzzle. Existing unfinished stage drafts remain resumable.

Completed puzzles update history, personal bests, streaks, Profile and Reports without incrementing the training-session count. The same route efficiency score is used in the result screen and score history. Perfect-accuracy achievements exclude routes with invalid attempts.

## Verification
Tests cover all three approved shortest distances, 120 generated puzzles, ordered checkpoints, key/gate restrictions, obstacles, move limits, efficiency scoring, persistence, profile isolation, duplicate rewards, background timing, difficulty suggestions, UI controls, and phone-size touch targets.
