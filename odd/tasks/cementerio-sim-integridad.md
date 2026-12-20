# Cementerio de los Bytes — Bugfix: muerte silenciosa de enemigos e integridad de la simulación
Proyecto en /Volumes/Externo/survivor. Hallazgo del spot-check del orquestador (2026-06): la simulación headless del check falla intermitentemente.

## Specs
- S1: (evidencia, corrida 3) `FALLO: S2: 1 enemigos volvieron al pool SIN emitir muerta (desaparición sin muerte): [{"t":122.0,"tipo":"spam"}]` y `FALLO: S2: muertes con señal 674 != bajas registradas 675 (muerte silenciosa)`. Hay una ruta de muerte que devuelve el nodo al pool SIN emitir la señal `muerta` → no registra baja ni suelta gemas de XP. Root-cause por investigar en scripts/enemies/ y scripts/systems/ (armas de área, rejilla, popup/explosión, spam): toda muerte debe pasar por `morir()` → señal `muerta` → `GameState.registrar_baja()` + gemas. Corregir la ruta que se salta el flujo; añadir cobertura de test que mate cada tipo de enemigo por cada fuente de daño (proyectil, anillo, onda, chispa, rayo, dron, strike, contacto) y exija señal+baja+gema.
- S2: (evidencia, corrida 2) `la partida no subió de nivel 5 (nivel final: 4)` / `el arsenal acaba sin pasivos`: intermitencia probablemente causada por S1 (XP perdida en muertes silenciosas) y/o pacing headless. Tras arreglar S1, hacer la simulación del check DETERMINISTA (paso de tiempo fijo en vez de delta real ×time_scale, o bucle con deltas fijos) de modo que las aserciones de nivel/arsenal pasen 10/10 ejecuciones en la misma máquina; no relajar umbrales.
- S3: `godot --headless --path . -s tools/check_project.gd` verde 10/10 ejecuciones consecutivas; `--import` y `--quit-after 300` sin errores; sin regresiones en las comprobaciones existentes.

## Tasks
- T12 (S1-S3): Route: gentle-ai-worker. Commit: pendiente.

## Log
L1: (orquestador) corrida 2 y 3 del spot-check con los fallos literales citados en S1/S2.
