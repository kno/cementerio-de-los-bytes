# Graveyard of Bytes (Godot 4.8, GDScript) — Phases 1-3

Pixel art, vertical portrait base viewport 180x320 (single orientation, user decision; see FASES.md), Compatibility renderer, stretch `canvas_items` + aspect `expand`, integer scaling, nearest filter.

## Structure

- `scripts/{autoload,player,enemies,weapons,ui,systems}`, `scenes/`, `resources/`, `assets/`, `translations/`, `tools/`.
- Autoloads: `Platform`, `SaveManager` (user://save.json), `GameState`, `AudioManager`, `UIManager`.
- Campaign flow (T7, Phase 3): `scenes/main.tscn` is the entry point and hosts the
  complete flow in a `Flujo` layer: **menu** (`scenes/ui/menu.tscn`) → **stage selection**
  (`scenes/ui/stage_select.tscn`, progressive unlock saved in SaveManager) →
  **run** (main.tscn receives the stage) → **results** (`scenes/ui/results.tscn`,
  stats and next stage/retry/menu). `scenes/boot.tscn` is kept for the splash
  of later phases.
- Stages (T7): 5 stages with `StageData` in `resources/stages/*.tres` (name, tileset,
  duration 540-600 s, stat multipliers and wave table authored by minute
  segments: roster with weights, minimum density, interval, scripted events, miniboss;
  System Core with boss Corrupt Kernel). They are regenerated with `godot --headless --path . -s tools/gen_stages.gd`.
- Run systems (T2): player `SENTINEL.exe`, spatial grid
  (`scripts/systems/spatial_grid.gd`), spawner driven by the wave table
  (`scripts/systems/spawner.gd`, reads the active StageData), Ping.exe
  (`resources/weapons/ping_exe.tres`), bytes/XP, HUD (with boss/miniboss bar and
  infection bar) and floating touch joystick.
- Enemies (T6/T7): 6 types with a common API (`scripts/enemies/enemy_base.gd`) and per-type
  pools (`scripts/systems/enemy_pools.gd`, 320 fixed nodes, no instantiate at
  runtime); elites as minibosses; boss Corrupt Kernel with phases and its own bar.
  The **Popup** appears and disappears cyclically (1.4 s visible / 0.9 s hidden, by
  design): the hidden phase is a **semitransparent ghost** (it blinks before
  hiding as a warning) and meanwhile stays out of the grid — it cannot be hit until it reappears. The "disappearance"
  of enemies in the Cloud stage (stage 3, roster dominated by Popup) is this cycle, not
  a bug: verified with a headless simulation in `tools/check_project.gd` (no return to the pool
  without the `muerta` signal, bugfix cementerio-bugfix-playtest2 S2).
- Events, items and infection (T8): scripted events by table in `scripts/events/`
  (common API `iniciar(duracion)`/`activo`/signal `finalizado`: **Blue screen** freezes
  2 s and reduces spawns; **Popup rain** falls from above; **Overload** launches
  Bug/Spam waves) with accessible warning (HUD banner + sfx + ducking, disableable via
  `efectos_visual`); ground items (`scripts/systems/items.gd`): **Backup** (heals
  30 %), **Defrag** (damages/stuns in radius 90) and **Format** (area damage 55), every 60-90 s;
  **Infection level** (0-100 in `GameState.infeccion`): rises with time/events/elites,
  penalizes with +50 % spawns at infection 100, drops with Backup/Defrag, own bar in the
  HUD and reset per stage (full rule in FASES.md). Performance (S10) verified in
  `tools/check_project.gd`: 320 active (6 types + boss) with constant sub-pools, ~145 FPS.
- Phase 2 (T3): arsenal with 6 weapons and 6 passives in Resources (`resources/weapons/`,
  `resources/passives/`), 4 evolutions, level-up
  panel `Update available` with deterministic draw by seed
  (`scripts/systems/roll.gd`), Retry/quarantine/Skip, pooling of
  projectiles/waves/sparks and HUD with weapon/passive icons.
- Campaign meta (T7): crypto-bits accumulated per run and saved in SaveManager
  (`cripto_bits`); the shop (Control Panel) is Phase 4.
- `resources/palette.tres` (class `Palette`, 16 colors) and `resources/theme/main_theme.tres` (global Theme).
- es/en translations in `translations/translations.csv` (imported into `.translation`; ES by default). Godot does not auto-translate the scene `text`: keyed texts in UI scenes are resolved with `tr()` at runtime (menu, selection, results, boot; bugfix cementerio-bugfix-playtest2 S1).

## Commands

- Import: `godot --headless --path . --import`
- Startup without errors: `godot --headless --path . --quit-after 5`
- Verification: `godot --headless --path . -s tools/check_project.gd` (static Phases 1-3 + accelerated simulated run: spawner by table, kills, pools not growing, panel upgrades, menu flow, scan to 100 %, events/items/infection, density 300+ and full System Core stage with boss).
- Regenerate Theme: `godot --headless --path . -s tools/generate_theme.gd`
- Regenerate stages (StageData .tres): `godot --headless --path . -s tools/gen_stages.gd`
- Regenerate assets: `python3 -I tools/gen_sprites.py`, `python3 -I tools/gen_tilesets.py`, `python3 -I tools/gen_audio.py`, `python3 -I tools/gen_docs.py`
- The `[input]` section of `project.godot` comes from `tools/gen_project_godot.py` (hand-editable).

## Export to Web

The `Web` preset of `export_presets.cfg` exports to WebGL **without threads**
(`variant/thread_support=false` → `web_nothreads` templates), renderer
`gl_compatibility`, output `dist/index.html` (relative to the project) and
canvas adapted to the browser window (`html/canvas_resize_policy=2`);
the game keeps its pixel-art viewport 180x320 with stretch `canvas_items` +
`expand` + integer scaling defined in `project.godot`.

**Requirement:** export templates 4.8.stable installed
(macOS: `~/Library/Application Support/Godot/export_templates/4.8.stable/`;
in the editor: *Editor → Manage Export Templates*). `web_nothreads_release.zip` and
`web_nothreads_debug.zip` must exist. They are not downloaded
automatically in headless.

**Command** (from the project root; the output directory must exist
beforehand — the CLI does not create it; `dist/` is gitignored):

```bash
mkdir -p dist
godot --headless --path . --export-release "Web" dist/index.html
```

Generates `dist/index.html`, `index.js`, `index.wasm`, `index.pck` and icons
(`index.icon.png`, `index.apple-touch-icon.png`). The packaged main scene
is `res://scenes/main.tscn` (`run/main_scene`).

**Testing it:** serve `dist/` with a static server — opening the HTML with
`file://` does not work because the browser does not allow loading `index.pck` /
`index.wasm` from `file://`:

```bash
cd dist && python3 -m http.server 8080
```

Open `http://localhost:8080` (no Cross-Origin-Isolation headers: the build
does not use threads).
