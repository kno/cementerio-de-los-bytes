# AUDIO

Placeholders generados por síntesis simple con `tools/gen_audio.py` (onda cuadrada/triangular/diente de sierra/ruido)
y codificados con `ffmpeg` (codificador `vorbis` nativo, `-strict -2`) a **.ogg**. Regenerar:
`python3 -I tools/gen_audio.py` (sólo escribe los archivos que no existen; el audio de la Fase 1 no se toca).
El codificador nativo sólo admite 1-2 canales, por eso los archivos son estéreo.

## Convención de nombres (el AudioManager los carga por nombre)

- `assets/audio/sfx/<nombre>_<n>.ogg`: `play_sfx("<nombre>")` elige una variante al azar (n = 1..N) y varía el tono.
- `assets/audio/ui/<nombre>_<n>.ogg`: igual, en el bus UI.
- `assets/audio/music/capa_1|capa_2|capa_3.ogg` (bucle de 8 s, 120 bpm) y `menu.ogg`.
- Se admiten `.ogg` y `.wav`; los archivos ausentes se ignoran sin error.

Sfx de Fase 2 (cada arma tiene su nombre de disparo; `WeaponData.sfx` lo referencia):
`disparo_ping` (Ping.exe y Ping_of_Death), `disparo_firewall` (Firewall.dll y
Great_Firewall), `disparo_emp` (Pulso EMP y Blackout), `disparo_scan` (Scan_Beam y
Deep_Scan), `disparo_dron` (Antivirus_Drone) y `disparo_sudo` (Sudo_Strike).
`evoluciona` suena al elegir una evolución en el panel de nivel.

Sfx de Fase 3 (T6, enemigos y jefe): `aparicion_popup` (el Popup aparece),
`explota_popup` (el Popup explota al morir), `explosion_troyano` (muere el
Troyano tanque y explosiones escalonadas del jefe), `rugido_jefe` (Kernel
Corrupto: cambio de fase, embestida y muerte), `disparo_jefe` (proyectiles
del jefe) y `cripto_bonus` (bonus del Ransomware al morir).

Sfx de Fase 3 (T8, eventos, objetos e infección): `evento_aviso` (alarma de
dos tonos al dispararse un evento guionizado), `backup` (recogida del objeto
Backup), `defrag` (recogida del Defrag), `formatear` (recogida del Formatear)
y `infeccion` (aviso grave cuando el medidor de infección del HUD cruza 70).

## Buses

Master, Música, SFX, UI (creados por código si no existen). Volúmenes guardados en `user://save.json`.

## API (autoload AudioManager)

`play_sfx(nombre, prioridad=1, variacion_pitch=0.08, volumen_db=0)`, `set_volume(bus, 0..1)`,
`play_menu_music()`, `play_game_music()`, `set_layer_active(capa, activa)`, `stop_music()`, `duck(db, ...)`.
Límite de 12 voces; si no hay libres se roba la de menor prioridad (nunca una más importante).

## Archivos

| Archivo | Tamaño | Formato |
|---|---|---|
| `assets/audio/music/capa_1.ogg` | 20421 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/music/capa_2.ogg` | 51939 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/music/capa_3.ogg` | 30820 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/music/menu.ogg` | 35212 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/byte_1.ogg` | 4815 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/byte_2.ogg` | 4707 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/byte_3.ogg` | 4749 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/aparicion_popup_1.ogg` | 4924 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/aparicion_popup_2.ogg` | 4880 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/explota_popup_1.ogg` | 5934 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/explota_popup_2.ogg` | 5866 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/explosion_troyano_1.ogg` | 6051 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/explosion_troyano_2.ogg` | 6063 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/rugido_jefe_1.ogg` | 9158 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/rugido_jefe_2.ogg` | 9148 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/disparo_jefe_1.ogg` | 4276 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/disparo_jefe_2.ogg` | 4247 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/cripto_bonus_1.ogg` | 4573 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/cripto_bonus_2.ogg` | 4549 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/evento_aviso_1.ogg` | 6547 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/evento_aviso_2.ogg` | 6401 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/backup_1.ogg` | 4435 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/backup_2.ogg` | 4337 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/defrag_1.ogg` | 6185 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/defrag_2.ogg` | 6185 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/formatear_1.ogg` | 5759 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/formatear_2.ogg` | 5884 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/infeccion_1.ogg` | 7398 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/infeccion_2.ogg` | 7184 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/dano_1.ogg` | 5437 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/dano_2.ogg` | 5408 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/dano_3.ogg` | 5385 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/disparo_ping_1.ogg` | 5119 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/disparo_ping_2.ogg` | 5179 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/disparo_ping_3.ogg` | 5062 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/disparo_firewall_1.ogg` | 5590 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/disparo_firewall_2.ogg` | 5592 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/disparo_emp_1.ogg` | 6049 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/disparo_emp_2.ogg` | 6128 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/disparo_scan_1.ogg` | 4408 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/disparo_scan_2.ogg` | 4300 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/disparo_dron_1.ogg` | 4538 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/disparo_dron_2.ogg` | 4478 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/disparo_sudo_1.ogg` | 5346 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/disparo_sudo_2.ogg` | 5570 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/evoluciona_1.ogg` | 4584 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/evoluciona_2.ogg` | 4638 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/impacto_1.ogg` | 4647 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/impacto_2.ogg` | 4566 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/impacto_3.ogg` | 4614 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/level_up_1.ogg` | 6998 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/level_up_2.ogg` | 7241 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/level_up_3.ogg` | 7003 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/muerte_1.ogg` | 6729 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/muerte_2.ogg` | 6790 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/sfx/muerte_3.ogg` | 6725 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/ui/click_1.ogg` | 4602 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/ui/click_2.ogg` | 4655 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/ui/confirm_1.ogg` | 5237 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/ui/confirm_2.ogg` | 5778 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/ui/error_1.ogg` | 5647 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/ui/error_2.ogg` | 5741 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/ui/hover_1.ogg` | 4164 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |
| `assets/audio/ui/hover_2.ogg` | 4254 B | OGG Vorbis, 22050 Hz, estéreo (síntesis placeholder) |

## Packs CC0 recomendados (sustitución futura, sin atribución obligatoria)

- Kenney.nl — *Digital Audio*, *Interface Sounds*, *Sci-fi Sounds* (CC0): https://kenney.nl/assets?q=audio
- OpenGameArt — colección CC0 de música chiptune/synthwave: https://opengameart.org/art-search-advanced?field_art_licenses_tid%5B%5D=4
- Freesound (filtrar por licencia CC0): https://freesound.org
- Sonniss GDC Game Audio Bundles (uso libre en juegos): https://sonniss.com/gameaudiogdc
