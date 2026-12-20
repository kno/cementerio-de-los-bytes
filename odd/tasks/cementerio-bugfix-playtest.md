# Graveyard of Bytes — Playtest bugfix: ghost direction, laser, infinite background, bosses
Project at /Volumes/Externo/survivor. User report in real execution (browser).

## Specs
- S1: (user, literal) "after choosing an upgrade, the player keeps advancing in the last direction it was advancing." Probable cause: the joystick direction (touch or web-mouse) persists when the level panel opens/closes; on resume the player keeps moving. Fix: when the panel opens, reset the player direction and joystick state (including _activo_ratón on web, because the button released during the pause does not arrive); require a new touch to move.
- S2: (user, literal) "when the laser is launched, the origin stays where the player was even if it has moved." The Scan_Beam ray fixes the origin when firing. Fix: the ray origin must follow the player while the ray is active (or the ray must re-origin itself every frame from the player's current position).
- S3: (user, literal) "you can reach the end of the painted world and continue without background." The background TileMap is finite. Fix: the background must follow the player (re-center the TileMap at the player position quantized to the tile grid every frame, or equivalent) so that the painted world is effectively infinite; include parallax layers if they exist.
- S4: (user, literal) "I haven't managed to see a boss, neither final nor intermediate." Investigate and fix: headless playback of the placa_base stage with fixed seed up to minute 5 (miniboss scheduled at minute 4 in StageData) checking that the miniboss is REALLY instantiated/activated (not just spawner logic): active node exists, HP>0, visible; and the same for the kernel_corrupto boss in the nucleo stage at minute 7. If the spawn fails in the real scene (empty pool, badly referenced scene, elite flag, etc.), fix it. Also verify that the HUD boss bar appears.
- S5: After the fixes: green headless check with tests of the 4 bugs (RED first), web re-export to dist/ (no push; the orchestrator does it).

## Tasks
- T10 (S1-S5): Route: gentle-ai-worker. Commit: pending.

## Log
L1: user report (S1-S4 literals).
