---
name: tk3k-godot-harness
description: Runbook for the Three Kingdoms x RimWorld Godot 4.4.1 project — 4-stage headless verification harness, HarnessTestCase authoring, gdlint/gdformat static checks, and Godot MCP workflow. Use when implementing features, debugging GDScript, writing unit tests, or verifying builds in this repository.
---

# Three Kingdoms × RimWorld Godot 4 Harness Runbook

## Environment Bootstrap
Ensure Godot 4.4.1-stable is installed in `~/.local/bin/godot`:
```bash
bash scripts/setup_godot.sh
export PATH="${HOME}/.local/bin:${PATH}"
```

## Fast Edit-Verify Loop
After editing any `.gd` file, run targeted checks first:
```bash
# 1. Static lint (Python gdtoolkit, no Godot startup needed)
gdlint src/path/to/file.gd

# 2. Godot strict parse & static type check (treats untyped/unsafe as errors)
godot --headless --path . --check-only -s res://src/path/to/file.gd

# 3. Targeted unit test file (fast feedback)
bash scripts/harness/run_tests.sh --dir=res://tests/unit
```

## Full 4-Stage Verification Pipeline
Run before finishing a milestone or PR:
```bash
export PATH="${HOME}/.local/bin:${PATH}"

# Stage 0: Blueprint, 52-feature mapping, SQLite DDL & TK3K2 security check
python3 scripts/harness/verify_blueprint.py

# Stage 1: Global class cache refresh + strict type check + JSON/SQLite schema check
bash scripts/harness/check_syntax.sh
godot --headless --path . -s res://tools/harness/validate_data.gd -- --strict --require-all

# Stage 2: Full unit & integration test suite (writes reports/test_report.json)
bash scripts/harness/run_tests.sh

# Stage 3: Deterministic replay & LOD 0/1 offline equivalence
bash scripts/harness/run_sim.sh \
  --seed=18401 \
  --scenario=res://data/scenarios/yellow_turban_fief_start.json \
  --ticks=10000 \
  --checkpoint-interval=1000 \
  --verify-determinism \
  --verify-offline-equivalence

# Stage 4: Multi-client shared-world smoke & 10-table SQLite audit
python3 scripts/harness/run_net_smoke.py
python3 tools/harness/audit_verifier.py --db saves/world_state.db
```

## Writing Tests (`HarnessTestCase`)
This project uses its own zero-dependency headless runner (`tools/harness/test_runner.gd`) instead of GUT/GdUnit4:
- Place unit tests in `tests/unit/test_<feature>.gd`.
- Extend `HarnessTestCase` (`extends HarnessTestCase`).
- Every `test_*() -> void` method MUST execute at least one assertion (`assert_eq`, `assert_true`, `assert_false`, etc.) — `assertions_run == 0` fails automatically with `"Vacuous test forbidden"`.
- Keep tests deterministic: pass explicit seeds (`DeterministicRNG`) and fixed `SimClock` ticks.

## Using Godot MCP (`godot-mcp`)
When the `godot-mcp` MCP server is connected:
- Use `get_godot_version` and `get_project_info` to confirm the runtime environment.
- Use `run_project` + `get_debug_output` + `stop_project` to launch `scenes/main_client.tscn` or `scenes/headless_server.tscn` and inspect live runtime errors.
- Use `get_uid` / `update_project_uids` after moving or adding `.gd`/`.tscn` files so Godot 4.4+ `.uid` references stay consistent.
- Never let MCP overwrite uncommitted changes without checking `git status` first.
