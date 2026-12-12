# Project Rules — Three Kingdoms × RimWorld Shared-World Idle (Godot 4.4.1)

## 1. Engine & Language Baseline
- **Engine**: Godot **4.4.1-stable** (also verified on 4.7.2-stable via `scripts/setup_godot.sh`). Binary path: `~/.local/bin/godot`.
- **Language**: **Pure GDScript 2.0** (no C#, no Godot 3 APIs).
- **Target**: 2D (`Forward Plus` desktop / `gl_compatibility` Web HTML5/WASM, single-threaded).
- **Strict Static Typing (`project.godot` treats violations as errors `=2`)**:
  - Always declare explicit types for variables, parameters, typed collections (`Array[T]`), and function return types (`-> void`, `-> int`, `-> Dictionary`).
  - Avoid untyped `Variant` property/method access or unsafe casts (`unsafe_property_access=2`, `unsafe_method_access=2`, `unsafe_cast=2`, `unsafe_call_argument=2`).

## 2. Mandatory 3-Layer Code-First Architecture
1. **Layer 1 — Headless Deterministic Simulation (`src/core/`, `src/micro/`, `src/macro/`, `src/faction/`, `src/net/`, `src/persistence/`)**:
   - All domain/simulation classes MUST `extends RefCounted` (never `Node`) with an explicit `class_name`, plus `to_dict() -> Dictionary` and `static func from_dict(data: Dictionary)`.
   - **Integer Fixed-Point Only**: Store and compute resources, needs (`0..10000`), loyalty (`0..10000`), progress (`0..1000`), and prices (`price_bp`) in `int` (permille/basis points). Do not accumulate IEEE-754 `float` drift.
   - **Deterministic RNG Only**: NEVER call `randf()`, `randi()`, or `randomize()` inside simulation code. Use `DeterministicRNG` (`SplitMix64` keyed by `(world_seed, tick_id, entity_id, salt)`).
   - **No Wall-Clock Time in Simulation**: NEVER call `Time.get_ticks_msec()` or `Time.get_unix_time_from_system()` inside `src/micro/`, `src/macro/`, or `src/faction/`. Advance simulation strictly via `SimClock.tick_id`.
2. **Layer 2 — Declarative UTF-8 Data (`data/`, `assets/`)**:
   - Use pure UTF-8 JSON (`data/*.json`) and SQLite DDL (`data/schemas/world_state_schema.sql`).
   - Do NOT commit binary `.tres` resources or editor-only binary blobs. Keep `assets/` 100% commercially usable (`CC0-1.0`, `CC-BY-4.0`, `CC-BY-3.0`, `MIT`, `SIL-OFL-1.1`, or explicit `FREE-COMMERCIAL` with attribution) and registered in `data/assets_manifest.json` and `assets/ASSETS_ATTRIBUTION.md`.
3. **Layer 3 — Minimal Scenes & Programmatic UI (`scenes/`, `src/ui/`)**:
   - Keep `scenes/main_client.tscn` and `scenes/headless_server.tscn` minimal (<30 lines). Build UI programmatically in `src/ui/*.gd`.
   - UI scripts MUST NEVER mutate simulation state directly — dispatch declarative `Intent` commands and render read-only snapshots.
   - Connect signals in code (`signal.connect(...)`), not via opaque `.tscn` editor wiring.

## 3. Verification & Quality Gate (Run After Every Meaningful Change)
Always keep changes small and verify with the built-in harness before concluding:
- **Syntax & Lint**: `gdlint <edited_file.gd>` and `bash scripts/harness/check_syntax.sh`
- **Data Strict Validation**: `godot --headless --path . -s res://tools/harness/validate_data.gd -- --strict --require-all`
- **Unit & Integration Tests**: `bash scripts/harness/run_tests.sh` (all test classes extend `HarnessTestCase` and MUST execute at least 1 assertion; 0-assertion tests fail automatically)
- **Determinism & Replay (for simulation changes)**: `bash scripts/harness/run_sim.sh --seed=18401 --scenario=res://data/scenarios/yellow_turban_fief_start.json --ticks=1000 --checkpoint-interval=500 --verify-determinism --verify-offline-equivalence`
- **Multiplayer & SQLite Audit (for net/persistence changes)**: `python3 scripts/harness/run_net_smoke.py` and `python3 tools/harness/audit_verifier.py --db saves/world_state.db`

## 4. MCP & Scene Editing Discipline
- Commit or check `git status` before letting an MCP server modify scenes or project files.
- Prefer Godot MCP tools (`godot-mcp`) for running scenes, inspecting debug output, reading project info, and manipulating `.tscn`/UIDs rather than hand-editing complex `.tscn` text.
- Load specialized skills in `.agents/skills/` (e.g., `tk3k-godot-harness`, `godot-4-api-pitfalls`, `godot-control-layout`, `godot-signals`, `godot-verify`) whenever working in those areas.
