# Graveyard of Bytes — Bugfix: silent enemy death and simulation integrity
Project at /Volumes/Externo/survivor. Finding of the orchestrator's spot-check (2026-06): the check's headless simulation fails intermittently.

## Specs
- S1: (evidence, run 3) `FALLO: S2: 1 enemigos volvieron al pool SIN emitir muerta (desaparición sin muerte): [{"t":122.0,"tipo":"spam"}]` and `FALLO: S2: muertes con señal 674 != bajas registradas 675 (muerte silenciosa)`. There is a death path that returns the node to the pool WITHOUT emitting the `muerta` signal → it does not register a kill nor drop XP gems. Root-cause to investigate in scripts/enemies/ and scripts/systems/ (area weapons, grid, popup/explosion, spam): every death must go through `morir()` → signal `muerta` → `GameState.register_kill()` + gems. Fix the path that skips the flow; add test coverage that kills each enemy type by each damage source (projectile, ring, wave, spark, ray, drone, strike, contact) and requires signal+kill+gem.
- S2: (evidence, run 2) `la partida no subió de nivel 5 (nivel final: 4)` / `el arsenal acaba sin pasivos`: intermittency probably caused by S1 (XP lost in silent deaths) and/or headless pacing. After fixing S1, make the check simulation DETERMINISTIC (fixed time step instead of real delta ×time_scale, or loop with fixed deltas) so that the level/arsenal assertions pass 10/10 runs on the same machine; do not relax thresholds.
- S3: `godot --headless --path . -s tools/check_project.gd` green 10/10 consecutive runs; `--import` and `--quit-after 300` without errors; no regressions in the existing checks.

## Tasks
- T12 (S1-S3): Route: gentle-ai-worker. Commit: pending.

## Log
L1: (orchestrator) runs 2 and 3 of the spot-check with the literal failures quoted in S1/S2.
