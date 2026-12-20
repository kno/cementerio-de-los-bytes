# Graveyard of Bytes — Phase 1 (Godot 4.8, GDScript)
Project at /Volumes/Externo/survivor. Phase 1 of 6 of the original brief (see L1). Phases 2-6 are NOT touched.

## Specs
- S1: Godot 4.x project, "Compatibility" renderer, stretch mode `canvas_items`, aspect `expand`, vertical and horizontal orientation, safe areas (notch) on mobile. Chosen style: PIXEL ART, base resolution 320x180, integer scaling, nearest filter, coherent across the whole game.
- S2: Fixed palette (max 16 colors) in a `Palette` resource (background #0B0F1A, green #39FF14, cyan #00E5FF, magenta #FF2BD6, yellow #FFD400, red #FF3B30) always used; a single global Theme `.tres` (fonts, colors, button normal/hover/pressed/disabled/focus, panels, bars, tooltips). Free fonts (VT323 or Press Start 2P + one legible); if they cannot be downloaded, document it and use a fallback.
- S3: Ordered folder structure: assets/sprites, tilesets, ui, fx, audio; scenes/, scripts/, resources/. Modular scenes, signals, data in Resources, code commented in Spanish.
- S4: Autoloads: GameState, SaveManager (user:// with FileAccess), AudioManager, UIManager. Platform detection with OS.has_feature.
- S5: Controls: keyboard WASD/arrows, gamepad and FLOTANT touch virtual joystick (appears where it is touched; only on mobile/touch). Touch targets minimum 48 px.
- S6: AudioManager with Master, Música, SFX, UI buses; sliders saved (the full Options UI is a later phase, but the API and volume saving do happen); SFX with pitch variation and several versions, voice limit and priority; on web start audio after first touch/click. Generated audio placeholders + AUDIO.md.
- S7: Player SENTINEL.exe with provisional sprite (idle, run, damage; min 4 frames each) generated coherent with the palette; ASSETS.md with size/format/name of each file.
- S8: ONE enemy (Worm) with walk (≥4 frames) and death (disintegration/glitch), chasing the player, using object pooling from the start (no instantiate/free at runtime) and spatial grid.
- S9: Ping.exe weapon (data in Resource) with projectile, trail/glow, auto-aim at the nearest enemy; damage numbers with pixel font (normal/crit/heal).
- S10: Bytes (XP gems) dropped by enemies, picked up with magnet, pitch that rises when chaining; XP bar and level; minimal HUD: health, XP, scan bar (0-100 % in 15 min), kills. Full level-up NO (phase 2); the `level_up` signal suffices.
- S11: Texts via TranslationServer (es/en) from the start; ES by default.
- S12: Main playable scene: minimal menu/optional splash → run with provisional Mainboard background. It must open and run without errors with `godot --headless --quit-after`.

## Tasks
- T1 (S1-S4, S6, S7 assets/audio, S11): skeleton, palette, Theme, autoloads, AudioManager, provisional generated assets and audio, ASSETS.md, AUDIO.md, CREDITS.md. Route: gentle-ai-worker. Commit: pending (no own repo). Status: done; check_project GREEN (orchestrator, 2026-06).
- T2 (S5, S7-S10, S12): player, joystick, Worm with pooling, Ping.exe, bytes/XP, HUD, main scene. Depends on T1. Route: gentle-ai-worker. Commit: pending. Status: done; spot-check GREEN: 900 s simulation → scan 100 %, 154 kills, level 7, max pool 320/320, ~145 FPS headless with ≥250 enemies. Manual pending on mobile: touch joystick; real audio not tested in headless.

## Log
L1: (full user brief, "Cementerio de los Bytes", 6 phases with confirmation between each; full text in the original conversation, sections MULTIPLATAFORMA, PREMISA, DIRECCIÓN ARTÍSTICA, UI/UX, MÚSICA Y SONIDO, JUEGO, ARQUITECTURA, ENTREGA POR FASES).
L2: Orchestrator decisions: pixel art 320x180; the /Volumes/Externo/survivor directory has no own git repo (the detected repo is the volume root), no commits are made until decided.
L3: Phase 1 finished and verified by the orchestrator. User confirmation missing to move to Phase 2.
