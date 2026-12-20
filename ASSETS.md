# ASSETS

Sprites provisionales de pixel art generados por `tools/gen_sprites.py` con la paleta fija
(`resources/palette.gd`). Regenerar: `python3 -I tools/gen_sprites.py` desde la raíz del proyecto
(sólo escribe los archivos que no existen; los de la Fase 1 no se tocan).
Los tilesets de etapa (T7) se generan aparte con `python3 -I tools/gen_tilesets.py`.
Todos se importan con filtro nearest (ajuste global del proyecto). Convención de nombres:
`<entidad>_<animación>_<n>.png`, con n desde 0.

## Sprites (assets/sprites)

| Archivo | Tamaño | Formato |
|---|---|---|
| `assets/sprites/byte_gema.png` | 139 B | PNG RGBA 8x8 px |
| `assets/sprites/gusano_death_0.png` | 213 B | PNG RGBA 16x16 px |
| `assets/sprites/gusano_death_1.png` | 159 B | PNG RGBA 16x16 px |
| `assets/sprites/gusano_death_2.png` | 128 B | PNG RGBA 16x16 px |
| `assets/sprites/gusano_death_3.png` | 88 B | PNG RGBA 16x16 px |
| `assets/sprites/gusano_walk_0.png` | 155 B | PNG RGBA 16x16 px |
| `assets/sprites/gusano_walk_1.png` | 160 B | PNG RGBA 16x16 px |
| `assets/sprites/gusano_walk_2.png` | 164 B | PNG RGBA 16x16 px |
| `assets/sprites/gusano_walk_3.png` | 176 B | PNG RGBA 16x16 px |
| `assets/sprites/ping_proyectil.png` | 119 B | PNG RGBA 8x8 px |
| `assets/sprites/player_hurt_0.png` | 202 B | PNG RGBA 16x16 px |
| `assets/sprites/player_hurt_1.png` | 174 B | PNG RGBA 16x16 px |
| `assets/sprites/player_hurt_2.png` | 202 B | PNG RGBA 16x16 px |
| `assets/sprites/player_hurt_3.png` | 197 B | PNG RGBA 16x16 px |
| `assets/sprites/player_idle_0.png` | 183 B | PNG RGBA 16x16 px |
| `assets/sprites/player_idle_1.png` | 183 B | PNG RGBA 16x16 px |
| `assets/sprites/player_idle_2.png` | 179 B | PNG RGBA 16x16 px |
| `assets/sprites/player_idle_3.png` | 189 B | PNG RGBA 16x16 px |
| `assets/sprites/player_run_0.png` | 177 B | PNG RGBA 16x16 px |
| `assets/sprites/player_run_1.png` | 180 B | PNG RGBA 16x16 px |
| `assets/sprites/player_run_2.png` | 184 B | PNG RGBA 16x16 px |
| `assets/sprites/player_run_3.png` | 180 B | PNG RGBA 16x16 px |
| `assets/sprites/proyectil_sudo.png` | 100 B | PNG RGBA 12x12 px |
| `assets/sprites/proyectil_dron.png` | 93 B | PNG RGBA 8x8 px |
| `assets/sprites/onda_anillo.png` | 113 B | PNG RGBA 16x16 px |

### Enemigos y jefe de Fase 3 (T6, assets/sprites)

Cinco enemigos nuevos + jefe Kernel Corrupto: silueta y color distintos y
legibles con 300 en pantalla (paleta fija). Walk y muerte con 4 frames cada
uno; los frames de muerte son desintegraciones crecientes del mismo cuerpo.
El brillo de los élites (escala 1.5x) lo aplica el script (`EnemyBase`), no
el sprite. Generados por `tools/gen_sprites.py` (sección Fase 3).

| Archivo | Tamaño | Formato |
|---|---|---|
| `assets/sprites/troyano_walk_0.png` | 131 B | PNG RGBA 16x16 px |
| `assets/sprites/troyano_walk_1.png` | 133 B | PNG RGBA 16x16 px |
| `assets/sprites/troyano_walk_2.png` | 131 B | PNG RGBA 16x16 px |
| `assets/sprites/troyano_walk_3.png` | 133 B | PNG RGBA 16x16 px |
| `assets/sprites/troyano_death_0.png` | 133 B | PNG RGBA 16x16 px |
| `assets/sprites/troyano_death_1.png` | 128 B | PNG RGBA 16x16 px |
| `assets/sprites/troyano_death_2.png` | 118 B | PNG RGBA 16x16 px |
| `assets/sprites/troyano_death_3.png` | 92 B | PNG RGBA 16x16 px |
| `assets/sprites/popup_walk_0.png` | 125 B | PNG RGBA 16x16 px |
| `assets/sprites/popup_walk_1.png` | 126 B | PNG RGBA 16x16 px |
| `assets/sprites/popup_walk_2.png` | 125 B | PNG RGBA 16x16 px |
| `assets/sprites/popup_walk_3.png` | 126 B | PNG RGBA 16x16 px |
| `assets/sprites/popup_death_0.png` | 163 B | PNG RGBA 16x16 px |
| `assets/sprites/popup_death_1.png` | 154 B | PNG RGBA 16x16 px |
| `assets/sprites/popup_death_2.png` | 128 B | PNG RGBA 16x16 px |
| `assets/sprites/popup_death_3.png` | 89 B | PNG RGBA 16x16 px |
| `assets/sprites/spam_walk_0.png` | 116 B | PNG RGBA 16x16 px |
| `assets/sprites/spam_walk_1.png` | 116 B | PNG RGBA 16x16 px |
| `assets/sprites/spam_walk_2.png` | 116 B | PNG RGBA 16x16 px |
| `assets/sprites/spam_walk_3.png` | 116 B | PNG RGBA 16x16 px |
| `assets/sprites/spam_death_0.png` | 116 B | PNG RGBA 16x16 px |
| `assets/sprites/spam_death_1.png` | 111 B | PNG RGBA 16x16 px |
| `assets/sprites/spam_death_2.png` | 104 B | PNG RGBA 16x16 px |
| `assets/sprites/spam_death_3.png` | 85 B | PNG RGBA 16x16 px |
| `assets/sprites/bug_walk_0.png` | 148 B | PNG RGBA 16x16 px |
| `assets/sprites/bug_walk_1.png` | 150 B | PNG RGBA 16x16 px |
| `assets/sprites/bug_walk_2.png` | 148 B | PNG RGBA 16x16 px |
| `assets/sprites/bug_walk_3.png` | 150 B | PNG RGBA 16x16 px |
| `assets/sprites/bug_death_0.png` | 132 B | PNG RGBA 16x16 px |
| `assets/sprites/bug_death_1.png` | 122 B | PNG RGBA 16x16 px |
| `assets/sprites/bug_death_2.png` | 113 B | PNG RGBA 16x16 px |
| `assets/sprites/bug_death_3.png` | 91 B | PNG RGBA 16x16 px |
| `assets/sprites/ransomware_walk_0.png` | 122 B | PNG RGBA 16x16 px |
| `assets/sprites/ransomware_walk_1.png` | 125 B | PNG RGBA 16x16 px |
| `assets/sprites/ransomware_walk_2.png` | 126 B | PNG RGBA 16x16 px |
| `assets/sprites/ransomware_walk_3.png` | 124 B | PNG RGBA 16x16 px |
| `assets/sprites/ransomware_death_0.png` | 131 B | PNG RGBA 16x16 px |
| `assets/sprites/ransomware_death_1.png` | 130 B | PNG RGBA 16x16 px |
| `assets/sprites/ransomware_death_2.png` | 122 B | PNG RGBA 16x16 px |
| `assets/sprites/ransomware_death_3.png` | 94 B | PNG RGBA 16x16 px |
| `assets/sprites/kernel_corrupto_walk_0.png` | 248 B | PNG RGBA 32x32 px |
| `assets/sprites/kernel_corrupto_walk_1.png` | 252 B | PNG RGBA 32x32 px |
| `assets/sprites/kernel_corrupto_walk_2.png` | 248 B | PNG RGBA 32x32 px |
| `assets/sprites/kernel_corrupto_walk_3.png` | 252 B | PNG RGBA 32x32 px |
| `assets/sprites/kernel_corrupto_death_0.png` | 344 B | PNG RGBA 32x32 px |
| `assets/sprites/kernel_corrupto_death_1.png` | 328 B | PNG RGBA 32x32 px |
| `assets/sprites/kernel_corrupto_death_2.png` | 269 B | PNG RGBA 32x32 px |
| `assets/sprites/kernel_corrupto_death_3.png` | 197 B | PNG RGBA 32x32 px |
| `assets/sprites/proyectil_jefe.png` | 105 B | PNG RGBA 8x8 px |

### Objetos en el suelo (Fase 3, T8, assets/sprites)

Backup (disco verde con cruz: cura), Defrag (platillos concéntricos cian:
limpia) y Formatear (estallido rojo con rayos: daño en área). Pixel art de
la paleta fija; el pulso de escala/brillo en pantalla lo aplica el script
(`scripts/systems/objetos.gd`), no el sprite. Generados por
`tools/gen_sprites.py` (sección T8).

| Archivo | Tamaño | Formato |
|---|---|---|
| `assets/sprites/item_backup.png` | 109 B | PNG RGBA 16x16 px |
| `assets/sprites/item_defrag.png` | 146 B | PNG RGBA 16x16 px |
| `assets/sprites/item_formatear.png` | 149 B | PNG RGBA 16x16 px |
| `assets/sprites/icono_infeccion.png` | 141 B | PNG RGBA 16x16 px |

El icono de infección (virus magenta con púas, barra del HUD, T8/S5) vive en
`assets/sprites/` y lo referencia `scenes/hud.tscn`.

## Tilesets (assets/tilesets)

| Archivo | Tamaño | Formato |
|---|---|---|
| `assets/tilesets/disco_duro.png` | 360 B | PNG RGBA 32x32 px |
| `assets/tilesets/nube.png` | 285 B | PNG RGBA 32x32 px |
| `assets/tilesets/nucleo.png` | 270 B | PNG RGBA 32x32 px |
| `assets/tilesets/placa_base.png` | 248 B | PNG RGBA 32x32 px |

### Tilesets de etapa (T7, Fase 3)

Placeholder pixel art en la paleta fija, oscuros y sutiles para mantener la
legibilidad con 300+ enemigos: **Disco Duro** (sectores/platos con brazo
actuador), **Nube** (nodos y conexiones de centro de datos) y **Núcleo**
(trazado de circuito con núcleo central). Generados por
`tools/gen_tilesets.py` (se reescriben al regenerar: son artefactos 100 %
generados). La etapa 4 (sector corrupto) reutiliza `placa_base.png`: su
variación es de dificultad (multiplicadores de StageData), no de arte.

## UI (assets/ui)

| Archivo | Tamaño | Formato |
|---|---|---|
| `assets/ui/icono_bajas.png` | 127 B | PNG RGBA 16x16 px |
| `assets/ui/icono_escaneo.png` | 152 B | PNG RGBA 16x16 px |
| `assets/ui/icono_vida.png` | 145 B | PNG RGBA 16x16 px |
| `assets/ui/icono_xp.png` | 172 B | PNG RGBA 16x16 px |

### Iconos de armas (Fase 2, assets/ui)

| Archivo | Tamaño | Formato |
|---|---|---|
| `assets/ui/icono_arma_ping.png` | 107 B | PNG RGBA 16x16 px |
| `assets/ui/icono_arma_firewall.png` | 135 B | PNG RGBA 16x16 px |
| `assets/ui/icono_arma_emp.png` | 132 B | PNG RGBA 16x16 px |
| `assets/ui/icono_arma_scan.png` | 108 B | PNG RGBA 16x16 px |
| `assets/ui/icono_arma_dron.png` | 124 B | PNG RGBA 16x16 px |
| `assets/ui/icono_arma_sudo.png` | 113 B | PNG RGBA 16x16 px |
| `assets/ui/icono_arma_ping_of_death.png` | 147 B | PNG RGBA 16x16 px |
| `assets/ui/icono_arma_great_firewall.png` | 147 B | PNG RGBA 16x16 px |
| `assets/ui/icono_arma_blackout.png` | 138 B | PNG RGBA 16x16 px |
| `assets/ui/icono_arma_deep_scan.png` | 149 B | PNG RGBA 16x16 px |

### Iconos de pasivos (Fase 2, assets/ui)

| Archivo | Tamaño | Formato |
|---|---|---|
| `assets/ui/icono_pasivo_ram.png` | 110 B | PNG RGBA 16x16 px |
| `assets/ui/icono_pasivo_cpu.png` | 117 B | PNG RGBA 16x16 px |
| `assets/ui/icono_pasivo_ssd.png` | 104 B | PNG RGBA 16x16 px |
| `assets/ui/icono_pasivo_ventilador.png` | 167 B | PNG RGBA 16x16 px |
| `assets/ui/icono_pasivo_usb.png` | 108 B | PNG RGBA 16x16 px |
| `assets/ui/icono_pasivo_power.png` | 155 B | PNG RGBA 16x16 px |

## Fuentes (assets/fonts)

UI Kit v2 "SENTINEL.EXE" (T1, S2; ambas OFL, descargadas del repositorio oficial
[google/fonts](https://github.com/google/fonts), directorio `ofl/`):

| Archivo | Tamaño | Formato |
|---|---|---|
| `assets/fonts/PressStart2P-Regular.ttf` | 118204 B | TrueType (OFL) |
| `assets/fonts/OFL-PressStart2P.txt` | — | Licencia OFL (Press Start 2P) |
| `assets/fonts/IBMPlexMono-Regular.ttf` | 135580 B | TrueType (OFL) |
| `assets/fonts/OFL-IBMPlexMono.txt` | — | Licencia OFL (IBM Plex Mono) |

Roles según el kit: **Press Start 2P** para titulares y cifras (12-36 px,
solo mayúsculas; variación de Theme `Titulo` y números de daño) e **IBM Plex
Mono** para consola, cuerpo y etiquetas (13 px por defecto). El Theme global
se regenera con `godot --headless --path . -s tools/generate_theme.gd`.

Legado (pre-kit v2, sin uso en el Theme): `VT323-Regular.ttf` y
`Inter-Variable.ttf` (con sus licencias `OFL-VT323.txt` / `OFL-Inter.txt`) se
conservan como fallback monoespácido/legible; si una fuente del kit no se
pudiera descargar, el Theme usaría la fuente por defecto de Godot como
fallback. En esta entrega **ambas fuentes del kit se descargaron
correctamente** desde el repositorio oficial google/fonts.

## Otros

- `icon.svg`: icono del proyecto (SVG, 128x128).
- `resources/theme/main_theme.tres`: Theme único; se regenera con
  `godot --headless --path . -s tools/generate_theme.gd`.
