# Cementerio de los Bytes — Ajuste de diseño: UI Kit v2 (SENTINEL.EXE)
Proyecto en /Volumes/Externo/survivor. Fuente: ~/Downloads/SENTINEL.EXE – Diseño de juego.pdf (4 páginas; imágenes extraídas en /tmp/sentinel_imgs/img-000..003.png como referencia visual). El usuario creó el PDF "para un ajuste de diseño": el kit v2 APRUEBA una dirección única (terminal retro 1994 con disciplina de producto) que reemplaza la elección entre los 3 artboards de design/cementerio-grafico/.

## Specs
- S1: Paleta con significado fijo (sustituye hex vigentes en resources/palette): FONDO #070A12, PANEL #0C1424, LÍNEA #1E2B45, TEXTO #E6EEFF, SISTEMA #3DE0FF, VIDA #7CFF5B, ALERTA #FFC933, INFECCIÓN #FF3EC8, CRÍTICO #FF4D5E. Regla del kit: cada color significa una sola cosa; máximo dos acentos por pantalla fuera del campo de juego.
- S2: Tipografía: titulares y cifras PRESS START 2P (12-36 px, solo mayúsculas); consola y etiquetas IBM PLEX MONO (cuerpo 12-14 px interlineado 1,5; etiquetas 11 px tracking +10-20%). Ambas OFL; descargar de fuentes oficiales a assets/fonts y actualizar el Theme global.
- S3: Componentes: barras segmentadas (segmento 12 px, hueco 3 px); botones primario/secundario y etiquetas con táctil mínimo 44 px; bordes biselados de píxel; paneles #0C1424 con borde #1E2B45.
- S4: Pantalla de título (mock página 1): cabecera "SECTOR-7 · EN LÍNEA · V1.0" y "(C) 1994 BYTEWORKS · ANTIVIRUS"; ventana de consola con líneas MEM CHK / MONTAR / PROCESOS PARÁSITOS / INFECCIÓN CRÍTICA con efecto de escritura; botones JUGAR (primario), OPCIONES, SALIR (web); línea de récord RÉCORD / BAJAS / N.MÁX desde SaveManager.
- S5: HUD (mock página 2): TIEMPO 04:32, BAJAS 0128, ESCANEO 42%, DEF: /SECTOR-7; VIDA 70/100 segmentada; XP N.4; INFECC. 25%; números de daño con color crítico/normal; ranuras de arma con nivel (N.2, N.1, VACÍO) y nombre (p. ej. FIREWALL-BREAKER, PURGA).
- S6: Panel de subida de nivel (mock página 3): cabecera "SUBIDA DE NIVEL · N.x → N.y", "ELIGE UNA MEJORA", línea TU BUILD con armas/pasivos actuales; tarjetas con nombre + flecha de nivel (N.2 → N.3 / NUEVO) + descripción corta; pie "TOCA UNA MEJORA PARA INSTALARLA"; botones REINTENTAR (n) y OMITIR · +50 XP.
- S7: Sprites: cuadrículas de 7-24 px escaladas en múltiplos enteros (regla de escalado del kit); auditar los sprites provisionales y documentar la regla en ASSETS.md. No añadir mecánicas nuevas (COFRE/CANDADO del kit son Fase 4).
- S8: Todo texto tr() es/en; los mocks están en español (es por defecto).
- S9: Verificación: check headless verde (tema/paleta/fuentes aplicados, textos sin claves crudas), export web regenerado.

## Tasks
- T1 (S1-S3): paleta, fuentes y Theme v2. Route: gentle-ai-worker. Commit: slice 1.
- T2 (S4-S6): título, HUD y panel de nivel según mocks. Depende de T1. Route: gentle-ai-worker (continuar el mismo si procede). Commit: slice 2.
- T3 (S7-S9): sprites/escalado, textos, verificación y export. Depende de T2. Route: gentle-ai-worker. Commit: slice 3.

## Log
L1: (usuario) "se ha creado ~/Downloads/SENTINEL.EXE – Diseño de juego.pdf para un ajuste de diseño". Contenido extraído con pdftotext; imágenes en /tmp/sentinel_imgs/.
