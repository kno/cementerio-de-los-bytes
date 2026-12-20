# Graveyard of Bytes — Playtest bugfix 2: start screen and disappearing enemies (Cloud stage)
Project at /Volumes/Externo/survivor. User report: "fix the start screen also I'm at level 3 and the enemies disappear without having killed them".

## Specs
- S1: (user, literal) "fix the start screen". Orchestrator's verified diagnosis: the menu (scenes/ui/menu.tscn) and boot.tscn show the RAW KEYS ("GAME_TITLE", "MENU_PLAY", "MENU_OPTIONS", "MENU_QUIT") instead of the translated texts — Godot does not auto-translate the `text` of these scenes. The keys DO exist in translations/translations.csv (GAME_TITLE=Cementerio de los Bytes, etc.). Fix: apply tr() at runtime (menu.gd _ready and any other scene with keyed text: boot.tscn, seleccion_etapa, resultados, hud if applicable — audit ALL scenes with keyed text) and verify with a headless test that no visible Label/Button is left with text equal to a translation key.
- S2: (user, literal) "I'm at level 3 and the enemies disappear without having killed them". Level 3 = Cloud stage, whose roster is dominated by Popup (cycle 1.4 s visible / 0.9 s hidden by design — can be confused with a bug). INVESTIGATE WITH EVIDENCE before fixing: headless simulation of the nube stage with fixed seed, tracking the active population by type over time and detecting nodes that disappear WITHOUT emitting the muerta signal (returned to the pool, freed, hidden, or off-grid). Candidate causes: (a) the Popup cycle is perceived as disappearance (if it is only this, it is NOT a bug: document and maybe make the cycle less confusing, e.g. blink/semitransparent instead of invisible); (b) some system returns enemies to the pool erroneously (density, distance, events); (c) the pool recycles actives. Fix according to the cause found; if it is (a), improve Popup readability (ghost/blink) instead of removing the cycle.
- S3: After fixes: green headless check with tests (S1: no raw text in UI scenes; S2: the cause found and the fix verifiable), web re-export to dist/ (no push; the orchestrator does it).

## Tasks
- T11 (S1-S3): Route: gentle-ai-worker. Commit: pending.

## Log
L1: user report (S1, S2 literals).
