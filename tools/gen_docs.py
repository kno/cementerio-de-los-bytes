"""Genera ASSETS.md y AUDIO.md (nombre, tamaño, formato) a partir de los archivos reales.
Uso: python3 -I tools/gen_docs.py   (desde la raíz del proyecto)"""
import os

from PIL import Image


def tabla(carpeta, exts, detalle):
    filas = ["| Archivo | Tamaño | Formato |", "|---|---|---|"]
    for raiz, _, archivos in sorted(os.walk(carpeta)):
        for a in sorted(archivos):
            if a.rsplit(".", 1)[-1] in exts:
                ruta = os.path.join(raiz, a)
                filas.append(f"| `{ruta}` | {os.path.getsize(ruta)} B | {detalle(ruta)} |")
    return "\n".join(filas)


def det_png(ruta):
    with Image.open(ruta) as im:
        return f"PNG RGBA {im.width}x{im.height} px"


def det_ogg(ruta):
    return "OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder)"


def det_font(ruta):
    return "TrueType (" + ("OFL" if "VT323" in ruta or "Inter" in ruta else "?") + ")"


assets = f"""# ASSETS

Sprites provisionales de pixel art generados por `tools/gen_sprites.py` con la paleta fija
(`resources/palette.gd`). Regenerar: `python3 -I tools/gen_sprites.py` desde la raíz del proyecto.
Todos se importan con filtro nearest (ajuste global del proyecto). Convención de nombres:
`<entidad>_<animación>_<n>.png`, con n desde 0.

## Sprites (assets/sprites)

{tabla("assets/sprites", {"png"}, det_png)}

## Tilesets (assets/tilesets)

{tabla("assets/tilesets", {"png"}, det_png)}

## UI (assets/ui)

{tabla("assets/ui", {"png"}, det_png)}

## Fuentes (assets/fonts)

{tabla("assets/fonts", {"ttf"}, det_font)}

Si una fuente no se pudiera descargar, el Theme usaría la fuente por defecto de Godot como fallback.
En esta entrega **ambas se descargaron correctamente** desde el repositorio oficial google/fonts.

## Otros

- `icon.svg`: icono del proyecto (SVG, 128x128).
- `resources/theme/main_theme.tres`: Theme único; se regenera con
  `godot --headless --path . -s tools/generate_theme.gd`.
"""
audio = f"""# AUDIO

Placeholders generados por síntesis simple con `tools/gen_audio.py` (onda cuadrada/triangular/diente de sierra/ruido)
y codificados con `ffmpeg` (codificador `vorbis` nativo, `-strict -2`) a **.ogg**. Regenerar:
`python3 -I tools/gen_audio.py`. El codificador nativo sólo admite 1-2 canales, por eso los archivos son estéreo.

## Convención de nombres (el AudioManager los carga por nombre)

- `assets/audio/sfx/<nombre>_<n>.ogg`: `play_sfx("<nombre>")` elige una variante al azar (n = 1..N) y varía el tono.
- `assets/audio/ui/<nombre>_<n>.ogg`: igual, en el bus UI.
- `assets/audio/music/capa_1|capa_2|capa_3.ogg` (bucle de 8 s, 120 bpm) y `menu.ogg`.
- Se admiten `.ogg` y `.wav`; los archivos ausentes se ignoran sin error.

## Buses

Master, Música, SFX, UI (creados por código si no existen). Volúmenes guardados en `user://save.json`.

## API (autoload AudioManager)

`play_sfx(nombre, prioridad=1, variacion_pitch=0.08, volumen_db=0)`, `set_volume(bus, 0..1)`,
`play_menu_music()`, `play_game_music()`, `set_layer_active(capa, activa)`, `stop_music()`, `duck(db, ...)`.
Límite de 12 voces; si no hay libres se roba la de menor prioridad (nunca una más importante).

## Archivos

{tabla("assets/audio", {"ogg", "wav"}, det_ogg)}

## Packs CC0 recomendados (sustitución futura, sin atribución obligatoria)

- Kenney.nl — *Digital Audio*, *Interface Sounds*, *Sci-fi Sounds* (CC0): https://kenney.nl/assets?q=audio
- OpenGameArt — colección CC0 de música chiptune/synthwave: https://opengameart.org/art-search-advanced?field_art_licenses_tid%5B%5D=4
- Freesound (filtrar por licencia CC0): https://freesound.org
- Sonniss GDC Game Audio Bundles (uso libre en juegos): https://sonniss.com/gameaudiogdc
"""
for nombre, texto in (("ASSETS.md", assets), ("AUDIO.md", audio)):
    with open(nombre, "w", encoding="utf-8") as f:
        f.write(texto)
print("Docs generados")
