# Cementerio de los Bytes — Bugfix playtest 2: pantalla de inicio y enemigos que desaparecen (etapa Nube)
Proyecto en /Volumes/Externo/survivor. Reporte del usuario: "arregla la pantalla de inicio además estoy en el nivel 3 y los enemigos desaparecen sin haberlos matado".

## Specs
- S1: (usuario, literal) "arregla la pantalla de inicio". Diagnóstico verificado del orquestador: el menú (scenes/ui/menu.tscn) y boot.tscn muestran las CLAVES CRUDAS ("GAME_TITLE", "MENU_PLAY", "MENU_OPTIONS", "MENU_QUIT") en vez de los textos traducidos — Godot no auto-traduce el `text` de estas escenas. Las claves SÍ existen en translations/translations.csv (GAME_TITLE=Cementerio de los Bytes, etc.). Fix: aplicar tr() en runtime (menu.gd _ready y cualquier otra escena con text clave: boot.tscn, seleccion_etapa, resultados, hud si procede — auditar TODAS las escenas con text de clave) y verificar con test headless que ningún Label/Button visible queda con texto igual a una clave de traducción.
- S2: (usuario, literal) "estoy en el nivel 3 y los enemigos desaparecen sin haberlos matado". Nivel 3 = etapa Nube, cuyo roster está dominado por Popup (ciclo 1.4 s visible / 0.9 s oculto por diseño — puede confundirse con bug). INVESTIGAR CON EVIDENCIA antes de fixear: simulación headless de la etapa nube con semilla fija, rastreando por tipo la población activa a lo largo del tiempo y detectando nodos que desaparecen SIN emitir la señal muerta (devueltos al pool, liberados, ocultos, o fuera de rejilla). Causas candidatas: (a) el ciclo del Popup se percibe como desaparición (si es solo esto, NO es bug: documentar y quizá hacer el ciclo menos confuso, p.ej. parpadeo/semitransparente en vez de invisible); (b) algún sistema devuelve enemigos al pool erróneamente (densidad, distancia, eventos); (c) el pool recicla activos. Fix según causa encontrada; si es (a), mejorar la legibilidad del Popup (ghost/parpadeo) en vez de quitar el ciclo.
- S3: Tras fixes: check headless verde con pruebas (S1: ningún text crudo en escenas UI; S2: la causa encontrada y el fix verificable), re-export web a dist/ (sin push; lo hace el orquestador).

## Tasks
- T11 (S1-S3): Route: gentle-ai-worker. Commit: pendiente.

## Log
L1: reporte del usuario (S1, S2 literales).
