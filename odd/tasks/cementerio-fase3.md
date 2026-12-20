# Graveyard of Bytes — Phase 3: Stage-based campaign, enemies, events and boss
Project at /Volumes/Externo/survivor. Phase 3 of 6. Structure chosen by the user (FASES.md "Design decision: stage-based campaign"): 5 stages ~8-10 min, authored wave table, fixed non-adaptive curve.

## Specs
- S1: New enemies besides Worm: **Trojan** (slow tank), **Popup** (appears/disappears, blocks space or explodes on death), **Spam** (fast swarm, many), **Bug** (erratic/zigzag, fast), **Ransomware** (elite:resistant, drops crypto-bits/chest). Each one: distinct silhouette and color legible with 300 on screen, walk animation (≥4 frames) and death (disintegration), distinct behavior, uses the existing pooling/spatial grid.
- S2: Final boss **Corrupt Kernel**: boss bar, attack phases (≥2), projectiles/patterns, death with its own sequence; minibosses per stage (Ransomware, Trojan swarm, giant Popup/Spam, Bug royal) reusing the same enemies with elite flags.
- S3: Table-driven scripted random events: **Blue screen** (inverts/alters spawns or brief blue screen with effect), **Popup rain** (Popup rain from above), **Overload** (quick wave of Bug/Spam with warning). Visual+sound warning (subtitles), effects disableable via existing settings.
- S4: Ground items: **Backup** (% heal), **Defrag** (cleanses/pushes nearby enemies or grants bonus XP), **Format** (area damage around the player). Spawn by wave/time.
- S5: Curse **Infection level**: gauge that rises with time/events/elite deaths and penalizes (e.g. more spawns or less XP); visible in HUD; resets per stage.
- S6: **StageData** (Resource .tres) per stage: name, map/tileset, wave table (minute bands: roster, min density, spawn interval, scripted events, miniboss/boss), enemy stat multiplier, duration. 5 stages: Mainboard, Hard Disk, Cloud, Mainboard corrupt sector, System Core (Corrupt Kernel).
- S7: Spawner reads StageData (replaces hardcoded waves); difficulty per stage = multiplier + roster.
- S8: Full flow: minimal menu → stage selection (progressive unlock, saved in SaveManager) → run → victory (boss/miniboss dead or time) / defeat → results screen with stats → next stage or retry.
- S9: Pixel art placeholder sprites coherent with the palette (generated, documented in ASSETS.md); new placeholder sfx documented in AUDIO.md; texts tr() es/en.
- S10: Performance: 300+ enemies with the 6 types + boss on mobile; pooling extended to all enemies and boss projectiles; headless check with full stage run green.

## Tasks
- T6 (S1, S2, S9-partial): enemies, elites and boss. Route: gentle-ai-worker. Commit: pending. Status: done and verified (orchestrator spot-check CHECK OK; EnemyBase + 5 enemies + Corrupt Kernel 3 phases + test_arena).
- T7 (S6, S7, S8, S9): StageData, table spawner, 5 stages, flow and results. Depends on T6. Route: gentle-ai-worker. Commit: pending. Status: done and verified (spot-check CHECK OK; menu→selection→run→results, boss bar, crypto-bits; placa_corrupta.tres garbage removed in T8).
- T8 (S3, S4, S5, S10): events, items, infection and performance. Depends on T7. Route: gentle-ai-worker. Commit: pending. Status: done and verified (spot-check 2/2 CHECK OK; ~145 FPS headless with 320/320 enemies). Infection rule: rises +0.05/s, +8/event, +5/elite death; decreases with Backup(-20)/Defrag(-10); penalizes only with +spawn rate (up to +50 %). Manual pending in real window: readability of the glitch and item pulse.

## Log
L1: original brief (cementerio-fase1.md).
L2: stage campaign decision (FASES.md + cementerio-diseno).
L3: user confirms "Yes, start Phase 3".
