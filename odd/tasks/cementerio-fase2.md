# Graveyard of Bytes — Phase 2 (Godot 4.8, GDScript)
Project at /Volumes/Externo/survivor. Phase 2 of 6 (see FASES.md). The full original brief is in odd/tasks/cementerio-fase1.md (Log L1). Phase 1 done; 3-6 NOT touched.

## Specs
- S1: Level-up with "Update available" panel (retro system window aesthetic): offers exactly 3 upgrade options (new weapon or upgrade of an existing weapon/passive, or new passive), with cards that enter staggered (Tween). Buttons: Retry (3 new options), Quarantine (excludes that option from future draws of this run), Skip (levels up without upgrade). The game pauses while the panel is open.
- S2: Weapons with 5 data levels in Resources (.tres with WeaponData): Ping.exe (done), Firewall.dll (ring/damage around), Pulso EMP (expanding wave that stuns/damages in area), Scan_Beam (ray/beam continuous or burst at the farthest/nearest enemy), Antivirus_Drone (orbital drone that shoots), Sudo_Strike (powerful directional strike with cooldown). Each weapon: damage, rate, projectiles, piercing, speed, radius/shape as applicable, crit; 5 levels with scaling and name/aspect change per level.
- S3: Passives (Resources): RAM extra (+max HP), CPU Overclock (+rate/projectile speed), SSD (+pickup radius/magnet), Cooling Fan (+projectiles or cooldown reduction), USB Cable (+projectiles/piercing), Power Supply (+damage). With level (e.g. 5) and cumulative effect applied to player/weapon stats.
- S4: Evolutions (Resources): Ping_of_Death (Ping.exe + Power Supply), Great_Firewall (Firewall.dll + RAM extra), Blackout (Pulso EMP + Cooling Fan), Deep_Scan (Scan_Beam + SSD). When the required weapon and passive reach max level, the next level-up offers the evolution instead of normal options; the evolution replaces the base weapon.
- S5: Extended pooling: projectiles of all weapons and particles use a pool (existing pool_nodos or MultiMesh for large volumes); the spatial grid is used for all weapon↔enemy queries; no instantiate/free at runtime; no per-frame allocations in hot loops.
- S6: HUD with weapon and passive icons with level; damage numbers for all types; shoot sfx per weapon (new names documented in AUDIO.md with generated placeholders if they do not exist).
- S7: Deterministic draw rules by seed saved in GameState (for Retry and tests): 3 distinct options, no duplicates, respecting quarantine.
- S8: All text with tr() es/en.

## Tasks
- T3 (S1-S7): all Phase 2 gameplay (related units, same writer). Route: gentle-ai-worker. Commit: pending. Status: done and verified (orchestrator, 2026-06). Spot-check finding: check simulation not deterministic (~1/3 failures "arsenal without passives"); fixed by seeding the world RNGs from the run seed ("mundo" group); check GREEN 3/3 orchestrator, 10/10 worker with fixed seed.

## Log
L1: original brief (see cementerio-fase1.md).
L2: Phase 2 authorized by the user ("let's go with the next phase"); it also asked to document all phases (done in FASES.md).
