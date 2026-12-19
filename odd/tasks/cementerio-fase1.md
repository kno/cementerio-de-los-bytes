# Cementerio de los Bytes — Fase 1 (Godot 4.8, GDScript)
Proyecto en /Volumes/Externo/survivor. Fase 1 de 6 del brief original (ver L1). Fases 2-6 NO se tocan.

## Specs
- S1: Proyecto Godot 4.x, renderer "Compatibility", stretch mode `canvas_items`, aspect `expand`, orientación vertical y horizontal, zonas seguras (notch) en móvil. Estilo elegido: PIXEL ART, resolución base 320x180, escalado entero, filtro nearest, coherente en todo el juego.
- S2: Paleta fija (máx. 16 colores) en un recurso `Palette` (fondo #0B0F1A, verde #39FF14, cian #00E5FF, magenta #FF2BD6, amarillo #FFD400, rojo #FF3B30) usada siempre; un único Theme `.tres` global (fuentes, colores, botón normal/hover/pressed/disabled/focus, paneles, barras, tooltips). Fuentes libres (VT323 o Press Start 2P + una legible); si no se pueden descargar, documentarlo y usar fallback.
- S3: Estructura de carpetas ordenada: assets/sprites, tilesets, ui, fx, audio; scenes/, scripts/, resources/. Escenas modulares, señales, datos en Resources, código comentado en español.
- S4: Autoloads: GameState, SaveManager (user:// con FileAccess), AudioManager, UIManager. Detección de plataforma con OS.has_feature.
- S5: Controles: teclado WASD/flechas, mando y joystick virtual táctil FLOTANTE (aparece donde se toca; sólo en móvil/touch). Objetivos táctiles mínimo 48 px.
- S6: AudioManager con buses Master, Música, SFX, UI; sliders guardados (la UI de Opciones completa es fase posterior, pero API y guardado de volúmenes sí); SFX con variación de tono y varias versiones, límite de voces y prioridad; en web iniciar audio tras primer toque/clic. Placeholders de audio generados + AUDIO.md.
- S7: Jugador SENTINEL.exe con sprite provisional (idle, correr, daño; mín. 4 frames cada una) generado coherente con paleta; ASSETS.md con tamaño/formato/nombre de cada archivo.
- S8: UN enemigo (Gusano) con caminar (≥4 frames) y muerte (desintegración/glitch), persecución al jugador, usando object pooling desde el inicio (sin instanciar/liberar en caliente) y rejilla espacial.
- S9: Arma Ping.exe (datos en Resource) con proyectil, estela/brillo, auto-apuntado al enemigo más cercano; números de daño con fuente pixel (normal/crítico/curación).
- S10: Bytes (gemas de XP) soltados por enemigos, recogida con imán, tono que sube al encadenar; barra de XP y nivel; HUD mínimo: vida, XP, barra de escaneo (0-100 % en 15 min), bajas. Subida de nivel completa NO (fase 2); basta señal `level_up`.
- S11: Textos vía TranslationServer (es/en) desde el inicio; ES por defecto.
- S12: Escena principal jugable: menú mínimo/splash opcional → partida con fondo Placa Base provisional. Debe abrir y ejecutar sin errores con `godot --headless --quit-after`.

## Tasks
- T1 (S1-S4, S6, S7 assets/audio, S11): esqueleto, paleta, Theme, autoloads, AudioManager, assets y audio provisionales generados por script, ASSETS.md, AUDIO.md, CREDITS.md. Route: gentle-ai-worker. Commit: pendiente (sin repo propio). Estado: hecho; check_project GREEN (orquestador, 2026-06).
- T2 (S5, S7-S10, S12): jugador, joystick, Gusano con pooling, Ping.exe, bytes/XP, HUD, escena principal. Depende de T1. Route: gentle-ai-worker. Commit: pendiente. Estado: hecho; spot-check GREEN: simulación 900 s → escaneo 100 %, bajas 154, nivel 7, pool máx 320/320, ~145 FPS headless con ≥250 enemigos. Pendiente manual en móvil: joystick táctil; audio real no probado en headless.

## Log
L1: (brief completo del usuario, "Cementerio de los Bytes", 6 fases con confirmación entre cada una; texto íntegro en la conversación original, secciones MULTIPLATAFORMA, PREMISA, DIRECCIÓN ARTÍSTICA, UI/UX, MÚSICA Y SONIDO, JUEGO, ARQUITECTURA, ENTREGA POR FASES).
L2: Decisiones del orquestador: pixel art 320x180; el directorio /Volumes/Externo/survivor no tiene repo git propio (el repo detectado es la raíz del volumen), no se hacen commits hasta decidir.
L3: Fase 1 terminada y verificada por el orquestador. Falta confirmación del usuario para pasar a Fase 2.
