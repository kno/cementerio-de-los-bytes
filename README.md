# Cementerio de los Bytes (Godot 4.8, GDScript) — Fases 1-3

Pixel art, viewport base vertical portrait 180x320 (orientación única, decisión del usuario; ver FASES.md), renderer Compatibility, stretch `canvas_items` + aspect `expand`, escalado entero, filtro nearest.

## Estructura

- `scripts/{autoload,player,enemies,weapons,ui,systems}`, `scenes/`, `resources/`, `assets/`, `translations/`, `tools/`.
- Autoloads: `Platform`, `SaveManager` (user://save.json), `GameState`, `AudioManager`, `UIManager`.
- Flujo de campaña (T7, Fase 3): `scenes/main.tscn` es la entrada y hospeda el flujo
  completo en una capa `Flujo`: **menú** (`scenes/ui/menu.tscn`) → **selección de etapa**
  (`scenes/ui/seleccion_etapa.tscn`, desbloqueo progresivo guardado en SaveManager) →
  **partida** (main.tscn recibe la etapa) → **resultados** (`scenes/ui/resultados.tscn`,
  estadísticas y siguiente etapa/reintentar/menú). `scenes/boot.tscn` queda para el splash
  de fases posteriores.
- Etapas (T7): 5 etapas con `StageData` en `resources/stages/*.tres` (nombre, tileset,
  duración 540-600 s, multiplicadores de stats y tabla de oleadas authored por tramos de
  minuto: roster con pesos, densidad mínima, intervalo, eventos guionizados, miniboss;
  núcleo con jefe Kernel
  Corrupto). Se regeneran con `godot --headless --path . -s tools/gen_stages.gd`.
- Sistemas de la partida (T2): jugador `SENTINEL.exe`, rejilla espacial
  (`scripts/systems/spatial_grid.gd`), spawner por tabla de oleadas
  (`scripts/systems/spawner.gd`, lee la StageData activa), Ping.exe
  (`resources/weapons/ping_exe.tres`), bytes/XP, HUD (con barra de jefe/miniboss y de
  infección) y joystick táctil flotante.
- Enemigos (T6/T7): 6 tipos con API común (`scripts/enemies/enemy_base.gd`) y pools por
  tipo (`scripts/systems/pools_enemigos.gd`, 320 nodos fijos, sin instantiate en
  caliente); élites como minibosses; jefe Kernel Corrupto con fases y barra propia.
  El **Popup** aparece y desaparece cíclicamente (1.4 s visible / 0.9 s oculto, por
  diseño): la fase oculta es un **fantasma semitransparente** (parpadea antes de
  ocultarse como aviso) y mientras tanto queda fuera de la rejilla — no se le puede
  dar hasta que reaparece. La "desaparición" de enemigos en la etapa Nube (etapa 3,
  roster dominado por Popup) es este ciclo, no un bug: verificado con simulación
  headless en `tools/check_project.gd` (ninguna devolución al pool sin señal `muerta`,
  bugfix cementerio-bugfix-playtest2 S2).
- Eventos, objetos e infección (T8): eventos guionizados por tabla en `scripts/events/`
  (API común `iniciar(duracion)`/`activo`/señal `finalizado`: **Pantallazo azul** congela
  2 s y reduce spawns; **Lluvia de popups** cae desde arriba; **Sobrecarga** lanza oleadas
  de Bug/Spam) con aviso accesible (banner HUD + sfx + ducking, desactivable vía
  `efectos_visual`); objetos en el suelo (`scripts/systems/objetos.gd`): **Backup** (cura
  30 %), **Defrag** (daña/aturde en radio 90) y **Formatear** (daño en área 55), cada 60-90 s;
  **Nivel de infección** (0-100 en `GameState.infeccion`): sube con tiempo/eventos/élites,
  penaliza con +50 % de spawns a infección 100, baja con Backup/Defrag, barra propia en el
  HUD y reset por etapa (regla completa en FASES.md). Rendimiento (S10) verificado en
  `tools/check_project.gd`: 320 activos (6 tipos + jefe) con sub-pools constantes, ~145 FPS.
- Fase 2 (T3): arsenal con 6 armas y 6 pasivos en Resources (`resources/weapons/`,
  `resources/passives/`), 4 evoluciones, panel de subida de nivel
  `Actualización disponible` con sorteo determinista por semilla
  (`scripts/systems/sorteo.gd`), Reintentar/cuarentena/Omitir, pooling de
  proyectiles/ondas/chispas y HUD con iconos de armas/pasivos.
- Meta de campaña (T7): cripto-bits acumulados por partida y guardados en SaveManager
  (`cripto_bits`); la tienda (Panel de Control) es fase 4.
- `resources/palette.tres` (clase `Palette`, 16 colores) y `resources/theme/main_theme.tres` (Theme global).
- Traducciones es/en en `translations/translations.csv` (se importan a `.translation`; ES por defecto). Godot no auto-traduce el `text` de las escenas: los textos con clave de las escenas UI se resuelven con `tr()` en runtime (menú, selección, resultados, boot; bugfix cementerio-bugfix-playtest2 S1).

## Comandos

- Importar: `godot --headless --path . --import`
- Arranque sin errores: `godot --headless --path . --quit-after 5`
- Verificación: `godot --headless --path . -s tools/check_project.gd` (estático Fases 1-3 + partida simulada acelerada: spawner por tabla, bajas, pools sin crecer, mejoras del panel, flujo de menús, escaneo al 100 %, eventos/objetos/infección, densidad 300+ y etapa completa de núcleo con jefe).
- Regenerar Theme: `godot --headless --path . -s tools/generate_theme.gd`
- Regenerar etapas (StageData .tres): `godot --headless --path . -s tools/gen_stages.gd`
- Regenerar assets: `python3 -I tools/gen_sprites.py`, `python3 -I tools/gen_tilesets.py`, `python3 -I tools/gen_audio.py`, `python3 -I tools/gen_docs.py`
- La sección `[input]` de `project.godot` salió de `tools/gen_project_godot.py` (editable a mano).

## Exportar a Web

El preset `Web` de `export_presets.cfg` exporta a WebGL **sin hilos**
(`variant/thread_support=false` → plantillas `web_nothreads`), renderer
`gl_compatibility`, salida `dist/index.html` (relativa al proyecto) y
canvas adaptado a la ventana del navegador (`html/canvas_resize_policy=2`);
el juego conserva su viewport pixel-art 180x320 con stretch `canvas_items` +
`expand` + escalado entero definidos en `project.godot`.

**Requisito:** plantillas de exportación 4.8.stable instaladas
(macOS: `~/Library/Application Support/Godot/export_templates/4.8.stable/`;
en el editor: *Editor → Manage Export Templates*). Deben existir
`web_nothreads_release.zip` y `web_nothreads_debug.zip`. No se descargan
automáticamente en headless.

**Comando** (desde la raíz del proyecto; el directorio de salida debe existir
antes — el CLI no lo crea; `dist/` está ignorado en git):

```bash
mkdir -p dist
godot --headless --path . --export-release "Web" dist/index.html
```

Genera `dist/index.html`, `index.js`, `index.wasm`, `index.pck` e iconos
(`index.icon.png`, `index.apple-touch-icon.png`). La escena principal empaquetada
es `res://scenes/main.tscn` (`run/main_scene`).

**Probarlo:** sirve `dist/` con un servidor estático — abrir el HTML con
`file://` no funciona porque el navegador no permite cargar `index.pck` /
`index.wasm` desde `file://`:

```bash
cd dist && python3 -m http.server 8080
```

Abrir `http://localhost:8080` (sin cabeceras Cross-Origin-Isolation: el build
no usa threads).
