# Graveyard of Bytes — Level panel UX improvement (Phase 2)
Project at /Volumes/Externo/survivor. User report in real execution after the orientation bugfix.

## Specs
- S1: (user, literal) "Before continuing the new weapon screens must be improved so they explain themselves." The panel cards must show a clear description of what each weapon/passive does (effect and relevant number), not just the name.
- S2: (user, literal) "the mechanic is not very good because they come out, when you finish a level several windows come out that overlap." Orchestrator diagnosis: (a) the cards tween `position:y` inside a VBoxContainer, and in Godot 4 the Container forces its own layout: the tween fights with the container and the cards overlap/flicker; (b) `_mostrar_tarjetas()` does `queue_free()` of the old cards (they are freed at the end of the frame) and adds the new ones immediately → one frame with old and new cards at once. Also it must be guaranteed that there is NEVER more than one visible window (chained level-ups = one after another).
- S3: (user, literal) "Ideally it would give you to choose between different types of options to gain those weapons or upgrade those passives or whatever." The draw of 3 options must give VARIETY of types: when there are at least 2 distinct categories available (new weapon, upgrade of equipped weapon, new passive, upgrade of equipped passive, evolution), the 3 options came from different categories; only if there is not enough variety it is filled with repeats. Deterministic by seed (keeps phase 2 S7).
- S4: New texts with tr() es/en; description data in the Resources (WeaponData/PassiveData), not hardcoded in the UI.

## Tasks
- T5 (S1-S4): panel UX (descriptions, anti-overlap, varied draw). Route: gentle-ai-worker. Commit: pending. Status: done and verified (orchestrator spot-check 3/3 CHECK OK, --quit-after clean). es/en descriptions in Resources, cards without position tween (only modulate), old cards retired with immediate remove_child, draw by distinct categories (deterministic), test SEMILLA_FIJA 12345→54321 (the previous one biased the automatic acceptance sequence without passives; only affects the headless check).

## Log
L1: user report (S1-S3 literals).
