# Cementerio de los Bytes — Ajustes de UI/UX multirresolución
Proyecto en /Volumes/Externo/survivor. Reporte del usuario (texto literal): "no caben todos los textos el texto que hace scroll desplaza los botones y no debería en la pantalla del juego la información con la vida y todo eso ocupa demasiado espacio". Además cuestiona si las pantallas fueron probadas en distintas resoluciones.

## Specs
- S1: Auditoría y corrección de desbordes de texto en TODAS las pantallas/paneles del juego en resoluciones representativas: 1280x720, 1366x768, 1920x1080 (desktop), 390x844 y 844x390 (móvil vertical/horizontal), 768x1024 (tablet). Ningún texto debe recortarse, solaparse ni salirse de su contenedor en ninguna de esas resoluciones; usar las herramientas de Godot que correspondan (stretch/viewport del proyecto, anclajes, contenedores, auto-size) según la configuración existente en project.godot.
- S2: El texto con scroll NO debe desplazar los botones: donde haya ScrollContainer (p. ej. panel de nivel, menú, resultados), los botones de acción quedan FIJOS fuera de la región scrolleable; el scroll solo afecta al área de texto/lista.
- S3: HUD de juego compacto: la información de vida/energía/etc. debe ocupar menos espacio (barras más delgadas/compactas, márgenes reducidos, sin cubrir el área de juego); mantener legibilidad en móvil.
- S4: Verificación: captura o medición automática del layout en las resoluciones de S1 (p. ej. script en tools/ que instancia las escenas UI y comprueba que los controles quedan dentro del viewport y que los botones no se mueven al hacer scroll), o capturas reales si el entorno lo permite; informe de evidencia por resolución.

## Tasks
- T14 (S1-S4): Route: gentle-ai-worker. Commit: pendiente.

## Log
L1: (usuario) reporte literal citado arriba.
