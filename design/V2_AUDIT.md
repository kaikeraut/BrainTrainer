# V2 audit

## Storage and recovery
Each profile owns its database and JSON mirrors. Migration imports a table in a transaction, compares every decoded payload, and preserves order. SQL failures fall back to the JSON history. State files are written to a completed temporary file before replacement. JSON mirrors support recovery and local analysis. Corrupt-header databases are preserved with a .corrupt suffix.

The SQLite records table stores name, ordinal and JSON payload. This preserves the complete existing event schema. SQL indexes the ordered records by table and ordinal.

The dependency is Godot SQLite v4.8 under the MIT license at https://github.com/2shady4u/godot-sqlite/releases/tag/v4.8. Windows x86_64 and Android arm64 debug/release binaries are included. The license is included in the Android package and About.

## Input, motion and feedback
Handedness changes response layout while preserving stimulus coordinates and response IDs. Spatial grids and reading order are not reversed. Timed tasks retain their exposure durations and reaction-time clocks. Reduced motion continues to suppress decorative animation without changing task difficulty. Corrective explanations and result pages provide textual information in addition to colour.

## Personalization
Difficulty remains per game and per profile. The existing staircase adjusts from actual responses, saved stage games preserve progress, and planning uses prior performance and pace. Spaced-grid due dates add priority only to eligible automatic plans. Explicit user game picks remain respected.

## Content
Run python tools/validate_content.py and python tools/validate_taskspec.py before accepting a bank expansion. Run the affected gameplay tests afterward. The content gate checks manifest uniqueness, scenes, vocabulary options and analogy pair structure. Generated logic uses explicit constraints; tower answers come from a complete shortest-path search.
