# Cementerio de los Bytes — Bugfix: control táctil en navegador web
Proyecto en /Volumes/Externo/survivor. Reporte del usuario: "el control táctil del navegador no funciona".

## Specs
- S1: (usuario, literal) "el control táctil del navegador no funciona". Diagnóstico del orquestador (dos bugs):
  (a) El nodo "Joystick" de scenes/main.tscn NO pertenece al grupo "joystick_tactil" (ni groups= en la escena ni add_to_group en scripts/systems/touch_joystick.gd), pero scripts/player/player.gd:92 lo busca por ese grupo → la dirección analógica nunca llega al jugador.
  (b) Platform.has_touch() (scripts/autoload/platform.gd) = is_mobile() or DisplayServer.is_touchscreen_available(): en el export Web, OS.has_feature("android"/"ios") es falso y is_touchscreen_available() no refleja el táctil del navegador → el joystick se ignora en web.
- S2: Fix: (a) añadir el nodo al grupo (en la escena o en _ready del joystick); (b) en web, activar el joystick cuando el navegador tenga touch real (JavaScriptBridge.eval("navigator.maxTouchPoints") > 0, con guarda para no-Web) y, además, permitir arrastre de ratón como joystick en web de escritorio para poder probarlo (el gate GameState.jugando() ya evita que interfiera con el panel de nivel pausado).
- S3: Verificación headless: test que simule InputEventScreenTouch/ScreenDrag vía Input.parse_input_event con GameState.jugando() y compruebe que player.direccion resultante cambia (RED antes del fix: falla por el grupo); en el check también verificar que Platform.has_touch() no reviente en headless/web.
- S4: Re-exportar web (preset Web, threads off) y republicar rama gh-pages (mismo flujo ya usado: export en la raíz, push, Pages legacy ya activo). Verificar que el nuevo index.wasm servido corresponde al build corregido.

## Tasks
- T9 (S1-S4): fix táctil web + republicación. Route: gentle-ai-worker (código+test+export); el orquestador hace el push/publish. Commit: pendiente.

## Log
L1: reporte del usuario (S1 literal).
