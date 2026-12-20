# Graveyard of Bytes — Fix: vertical orientation and level panel (Phases 1-2)
Project at /Volumes/Externo/survivor. Bugfix reported by the user in real execution (windowed, not headless).

## Specs
- S1: (user, literal) "Cannot pass a level the shooting upgrade window ends up off screen." Orchestrator diagnosis: the centered PanelContainer (PRESET_CENTER, custom_minimum_size Vector2(240,0)) of level_up_panel.gd has no height limit; with title+subtitle+3 cards+button row it exceeds the viewport height and overflows off screen, preventing button presses → game paused, level blocked at 1.
- S2: (user, literal) "Also I'm seeing that the system works badly in landscape. Let's switch to vertical display." Decision: the game switches to VERTICAL (portrait) orientation as the only mode; landscape mode is no longer a design goal.
- S3: Consequence of S2: vertical base viewport (e.g. 180x320, integer-scaled pixel art preserved), handheld portrait orientation, HUD/joystick/spawner/camera audited for the new format; nothing critical must end up off screen nor cover the action.
- S4: The level panel must ALWAYS fit in the viewport (compact and/or scroll if needed), centered within the safe areas, and the level flow must allow passing several levels in a row (chaining test).
- S5: Headless verification: extended check that instantiates the panel with 3 options and verifies that its rectangle stays within the viewport (and centered in safe area if applicable); simulation that levels up ≥5 times in a row accepting options.

## Tasks
- T4 (S1-S5): orientation + panel fix. Route: gentle-ai-worker. Commit: pending. Status: done and verified (orchestrator spot-check 3/3 CHECK OK, --import/--quit-after clean). Also fixed the _pendientes bug (each level-up required two acceptances and applied a double upgrade). Pending: user visual confirmation in a real window.

## Log
L1: user report (S1, S2 literals).
L2: user decision: vertical display.
