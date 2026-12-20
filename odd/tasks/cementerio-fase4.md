# Graveyard of Bytes — Phase 4: meta-progression
Project at /Volumes/Externo/survivor. Original brief (odd/tasks/cementerio-fase1.md, Log L1) and FASES.md. Phase 4 = meta-progression between runs.

## Specs (of the original brief)
- S1: **Crypto-bits** as persistent currency: earned per run (already exists `crypto_gained`/`add_crypto_bits` in the harness and SaveManager); the Control Panel spends them.
- S2: **Control Panel (shop)**: permanent upgrades buyable with crypto-bits, persisted in user:// via SaveManager: e.g. +initial HP, +base damage, +movement speed, +magnet radius, extra weapon/passive slot, character and map unlock. Retro UI coherent with UI Kit v2 (existing palette/theme), navigation with keyboard/gamepad/touch, and texts tr() es/en.
- S3: **Characters**: SENTINEL.exe (base), Root_Admin and Honeypot with their own stats and appearance; selection in the start menu (character selection screen) and unlock by crypto-bits/achievements.
- S4: **Achievements**: achievements list (e.g. first victory, X kills, survive N minutes, defeat the boss without losing HP, collect Y crypto-bits) with tracking in SaveManager and achievements screen; in-game notice on unlock.
- S5: Persistent **map/stage unlock** (already exists stage_solicitada/progressive unlock; integrate with achievements/crypto-bits if applicable).
- S6: Robust saving: save version migration (`version` field), do not corrupt existing saves; new data with defaults.
- S7: Verification: headless check with shop tests (purchase applies persistent stat and persists after reload), achievements (they unlock and persist), characters (stats applied), and no regression of the existing check.

## Tasks
- T16 (S1-S2): shop + persistent crypto-bits. Route: worker or inline. Commit: pending.
- T17 (S3): characters + selection. Commit: pending.
- T18 (S4-S6): achievements + unlocks + save migration. Commit: pending.
- T19 (S7): verification and export. Commit: pending.

## Log
L1: (user) "yes, with everything" — authorizes continuing with the pending items including Phase 4.
