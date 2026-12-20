# Graveyard of Bytes — Bugfix: touch control in web browser
Project at /Volumes/Externo/survivor. User report: "the touch control of the browser does not work".

## Specs
- S1: (user, literal) "the touch control of the browser does not work". Orchestrator diagnosis (two bugs):
  (a) The "Joystick" node of scenes/main.tscn does NOT belong to the "joystick_tactil" group (neither groups= in the scene nor add_to_group in scripts/systems/touch_joystick.gd), but scripts/player/player.gd:92 looks it up by that group → the analog direction never reaches the player.
  (b) Platform.has_touch() (scripts/autoload/platform.gd) = is_mobile() or DisplayServer.is_touchscreen_available(): in the Web export, OS.has_feature("android"/"ios") is false and is_touchscreen_available() does not reflect the browser's touch → the joystick is ignored on web.
- S2: Fix: (a) add the node to the group (in the scene or in the joystick's _ready); (b) on web, activate the joystick when the browser has real touch (JavaScriptBridge.eval("navigator.maxTouchPoints") > 0, with a guard for non-Web) and, additionally, allow mouse drag as joystick on desktop web to be able to test it (the GameState.jugando() gate already prevents it from interfering with the paused level panel).
- S3: Headless verification: test that simulates InputEventScreenTouch/ScreenDrag via Input.parse_input_event with GameState.jugando() and checks that the resulting player.direccion changes (RED before the fix: fails because of the group); in the check also verify that Platform.has_touch() does not blow up in headless/web.
- S4: Re-export web (Web preset, threads off) and republish gh-pages branch (same flow already used: export at the root, push, legacy Pages already active). Verify that the newly served index.wasm corresponds to the fixed build.

## Tasks
- T9 (S1-S4): web touch fix + republish. Route: gentle-ai-worker (code+test+export); the orchestrator does the push/publish. Commit: pending.

## Log
L1: user report (S1 literal).
