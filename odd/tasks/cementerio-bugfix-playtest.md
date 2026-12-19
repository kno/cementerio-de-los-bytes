# Cementerio de los Bytes — Bugfix playtest: dirección fantasma, laser, fondo infinito, jefes
Proyecto en /Volumes/Externo/survivor. Reporte del usuario en ejecución real (navegador).

## Specs
- S1: (usuario, literal) "después de hacer elegido una mejora, el jugador sigue avanzando en la última dirección que avanzaba." Causa probable: la dirección del joystick (táctil o ratón-web) persiste al abrir/cerrar el panel de nivel; al reanudar el jugador sigue moviéndose. Fix: al abrir el panel, resetear dirección del jugador y estado del joystick (incluido _activo_ratón en web, porque el botón soltado durante la pausa no llega); exigir toque nuevo para moverse.
- S2: (usuario, literal) "cuando se lanza el laser, el origen se queda donde estaba el jugador aunque este se haya movido." El rayo Scan_Beam fija el origen al disparar. Fix: el origen del rayo debe seguir al jugador mientras el rayo está activo (o el rayo debe re-origenarse cada frame desde la posición actual del jugador).
- S3: (usuario, literal) "se puede llegar al final del mundo pintado y continuar sin fondo." El TileMap de fondo es finito. Fix: el fondo debe seguir al jugador (re-centrar el TileMap en la posición del jugador cuantizada a la rejilla de tiles cada frame, o equivalente) para que el mundo pintado sea efectivamente infinito; incluir capas parallax si existen.
- S4: (usuario, literal) "no he llegado a ver a un jefe, ni final ni intermedio." Investigar y arreglar: reproducción headless de la etapa placa_base con semilla fija hasta el minuto 5 (miniboss programado al minuto 4 en StageData) comprobando que el miniboss se instancia/activa REALMENTE (no solo lógica del spawner): existe nodo activo, vida>0, visible; y lo mismo del jefe kernel_corrupto en etapa nucleo al minuto 7. Si el spawn falla en la escena real (pool vacío, escena mal referenciada, elite flag, etc.), arreglarlo. Verificar también que la barra de jefe del HUD aparece.
- S5: Tras los fixes: check headless verde con pruebas de los 4 bugs (RED antes), re-export web a dist/ (sin push; lo hace el orquestador).

## Tasks
- T10 (S1-S5): Route: gentle-ai-worker. Commit: pendiente.

## Log
L1: reporte del usuario (S1-S4 literales).
