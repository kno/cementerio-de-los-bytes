# Cementerio de los Bytes — Mejora UX del panel de nivel (Fase 2)
Proyecto en /Volumes/Externo/survivor. Reporte del usuario en ejecución real tras el bugfix de orientación.

## Specs
- S1: (usuario, literal) "Antes de seguir hay que mejorar las pantallas de las nuevas armas para que se expliquen." Las tarjetas del panel deben mostrar una descripción clara de qué hace cada arma/pasivo (efecto y número relevante), no solo el nombre.
- S2: (usuario, literal) "la mecánica no es muy buena porque salen, cuando termines un nivel salen varias ventanas que se superponen." Diagnóstico del orquestador: (a) las tarjetas tweenean `position:y` dentro de un VBoxContainer, y en Godot 4 el Container fuerza su propio layout: el tween pelea con el contenedor y las tarjetas se solapan/parpadean; (b) `_mostrar_tarjetas()` hace `queue_free()` de las tarjetas viejas (se liberan al final de frame) y añade las nuevas de inmediato → una frame con tarjetas viejas y nuevas a la vez. Además debe garantizarse que NUNCA haya más de una ventana visible (subidas encadenadas = una tras otra).
- S3: (usuario, literal) "Lo ideal sería que te diese a elegir entre distintos tipos de opciones para ganar esas armas o subir esos pasivos o lo que sea." El sorteo de 3 opciones debe dar VARIEDAD de tipos: cuando haya al menos 2 categorías distintas disponibles (arma nueva, mejora de arma equipada, pasivo nuevo, mejora de pasivo equipada, evolución), las 3 opciones salían de categorías distintas; solo si no hay bastante variedad se rellena con repeticiones. Determinista por semilla (mantiene S7 de fase 2).
- S4: Textos nuevos con tr() es/en; datos de descripción en los Resources (WeaponData/PassiveData), no hardcodeados en la UI.

## Tasks
- T5 (S1-S4): UX del panel (descripciones, anti-solapamiento, sorteo variado). Route: gentle-ai-worker. Commit: pendiente. Estado: hecho y verificado (spot-check orquestador 3/3 CHECK OK, --quit-after limpio). Descripciones es/en en Resources, tarjetas sin tween de position (solo modulate), tarjetas viejas retiradas con remove_child inmediato, sorteo por categorías distintas (determinista), SEMILLA_FIJA de test 12345→54321 (la anterior sesgaba la secuencia de aceptación automática sin pasivos; solo afecta al check headless).

## Log
L1: reporte del usuario (S1-S3 literales).
