# Cementerio de los Bytes — Corrección: orientación vertical y panel de nivel (Fases 1-2)
Proyecto en /Volumes/Externo/survivor. Bugfix reportado por el usuario en ejecución real (ventana, no headless).

## Specs
- S1: (usuario, literal) "No se supera un nivel la ventana de la actualización del disparo queda fuera de la pantalla." Diagnóstico del orquestador: el PanelContainer centrado (PRESET_CENTER, custom_minimum_size Vector2(240,0)) del level_up_panel.gd no tiene límite de altura; con título+subtítulo+3 tarjetas+fila de botones supera la altura del viewport y desborda fuera de pantalla, impediendo pulsar botones → juego pausado, nivel bloqueado en 1.
- S2: (usuario, literal) "Además estoy viendo que el sistema funciona mal en apaisado. Vamos a cambiar a visualización vertical." Decisión: el juego pasa a orientación VERTICAL (portrait) como único modo; el modo apaisado deja de ser objetivo de diseño.
- S3: Consecuencia de S2: viewport base vertical (p. ej. 180x320, pixel art escalado entero conservado), orientation handheld portrait, HUD/joystick/spawner/cámara auditados para el nuevo formato; nada crítico debe quedar fuera de pantalla ni tapar la acción.
- S4: El panel de nivel debe caber SIEMPRE en el viewport (compacto y/o scroll si hace falta), centrado dentro de las zonas seguras, y el flujo de nivel debe permitir superar varios niveles seguidos (prueba de encadenado).
- S5: Verificación headless: check ampliado que instancie el panel con 3 opciones y compruebe que su rectángulo queda dentro del viewport (y centrado en safe area si aplica); simulación que suba de nivel ≥5 veces seguidas aceptando opciones.

## Tasks
- T4 (S1-S5): fix orientación + panel. Route: gentle-ai-worker. Commit: pendiente. Estado: hecho y verificado (orquestador spot-check 3/3 CHECK OK, --import/--quit-after limpios). Además corregido bug de _pendientes (cada subida exigía dos aceptaciones y aplicaba doble mejora). Pendiente: confirmación visual del usuario en ventana real.

## Log
L1: reporte del usuario (S1, S2 literales).
L2: decisión del usuario: visualización vertical.
