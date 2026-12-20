# Graveyard of Bytes — Design adjustment: UI Kit v2 (SENTINEL.EXE)
Project at /Volumes/Externo/survivor. Source: ~/Downloads/SENTINEL.EXE – Diseño de juego.pdf (4 pages; images extracted in /tmp/sentinel_imgs/img-000..003.png as visual reference). The user created the PDF "for a design adjustment": the kit v2 APPROVES a single direction (retro terminal 1994 with product discipline) that replaces the choice between the 3 artboards of design/cementerio-grafico/.

## Specs
- S1: Palette with fixed meaning (replaces current hex in resources/palette): FONDO #070A12, PANEL #0C1424, LÍNEA #1E2B45, TEXTO #E6EEFF, SISTEMA #3DE0FF, VIDA #7CFF5B, ALERTA #FFC933, INFECCIÓN #FF3EC8, CRÍTICO #FF4D5E. Kit rule: each color means one single thing; maximum two accents per screen outside the play field.
- S2: Typography: headlines and figures PRESS START 2P (12-36 px, uppercase only); console and labels IBM PLEX MONO (body 12-14 px line spacing 1.5; labels 11 px tracking +10-20%). Both OFL; download from official fonts to assets/fonts and update the global Theme.
- S3: Components: segmented bars (segment 12 px, gap 3 px); primary/secondary buttons and labels with touch minimum 44 px; beveled pixel borders; panels #0C1424 with border #1E2B45.
- S4: Title screen (mock page 1): header "SECTOR-7 · ONLINE · V1.0" and "(C) 1994 BYTEWORKS · ANTIVIRUS"; console window with MEM CHK / MOUNT / PARASITE PROCESSES / CRITICAL INFECTION lines with typing effect; PLAY (primary), OPTIONS, QUIT (web) buttons; RECORD / KILLS / N.MAX record line from SaveManager.
- S5: HUD (mock page 2): TIME 04:32, KILLS 0128, SCAN 42%, DEF: /SECTOR-7; HEALTH 70/100 segmented; XP N.4; INFECC. 25%; damage numbers with crit/normal color; weapon slots with level (N.2, N.1, EMPTY) and name (e.g. FIREWALL-BREAKER, PURGA).
- S6: Level-up panel (mock page 3): header "LEVEL UP · N.x → N.y", "CHOOSE AN UPGRADE", YOUR BUILD line with current weapons/passives; cards with name + level arrow (N.2 → N.3 / NEW) + short description; footer "TOUCH AN UPGRADE TO INSTALL"; RETRY (n) and SKIP · +50 XP buttons.
- S7: Sprites: 7-24 px grids scaled in integer multiples (kit scaling rule); audit the provisional sprites and document the rule in ASSETS.md. Do not add new mechanics (the kit's CHEST/LOCK are Phase 4).
- S8: All text tr() es/en; the mocks are in Spanish (es by default).
- S9: Verification: green headless check (theme/palette/fonts applied, texts without raw keys), web export regenerated.

## Tasks
- T1 (S1-S3): palette, fonts and Theme v2. Route: gentle-ai-worker. Commit: slice 1.
- T2 (S4-S6): title, HUD and level panel per mocks. Depends on T1. Route: gentle-ai-worker (continue the same one if applicable). Commit: slice 2.
- T3 (S7-S9): sprites/scaling, texts, verification and export. Depends on T2. Route: gentle-ai-worker. Commit: slice 3.

## Log
L1: (user) "~/Downloads/SENTINEL.EXE – Diseño de juego.pdf has been created for a design adjustment". Content extracted with pdftotext; images in /tmp/sentinel_imgs/.
