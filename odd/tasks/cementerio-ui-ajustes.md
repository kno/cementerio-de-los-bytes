# Graveyard of Bytes — Multi-resolution UI/UX adjustments
Project at /Volumes/Externo/survivor. User report (literal text): "not all texts fit the text that scrolls moves the buttons and it should not in the game screen the information with the health and all that takes too much space". Also questions whether the screens were tested in different resolutions.

## Specs
- S1: Audit and fix text overflows in ALL game screens/panels in representative resolutions: 1280x720, 1366x768, 1920x1080 (desktop), 390x844 and 844x390 (mobile portrait/landscape), 768x1024 (tablet). No text must be cut off, overlap or escape its container in any of those resolutions; use the corresponding Godot tools (project stretch/viewport, anchors, containers, auto-size) according to the existing configuration in project.godot.
- S2: The scrolling text must NOT move the buttons: wherever there is a ScrollContainer (e.g. level panel, menu, results), the action buttons stay FIXED outside the scrollable region; scroll only affects the text/list area.
- S3: Compact game HUD: the health/energy/etc. information must take less space (thinner/compact bars, reduced margins, without covering the play area); keep legibility on mobile.
- S4: Verification: layout capture or automatic measurement in the S1 resolutions (e.g. script in tools/ that instantiates the UI scenes and checks that the controls stay within the viewport and that the buttons do not move when scrolling), or real captures if the environment allows it; evidence report per resolution.

## Tasks
- T14 (S1-S4): Route: gentle-ai-worker. Commit: pending.

## Log
L1: (user) literal report quoted above.
