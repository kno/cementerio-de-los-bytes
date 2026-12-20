class_name PopupRain
extends EventBase
## Popup rain (T8, S3): for X seconds Popups fall from above the
## camera (the spawner spawns them over the player's head, with
## dispersión horizontal; después persiguen como cualquier enemy). El notice
## audio/visual (banner + sfx + ducking) managed by main.gd/HUD when the
## event fires; here only the spawn effect lives.

const INTERVALO := 0.7 # segundos entre popups
const DISPERSION_X := 90.0 # dispersión horizontal alrededor del player

var _spawner: Node
var _acumulador := 0.0
## Popups soltados durante esta activación (depuración y comprobaciones).
var popups_llovidos := 0

func _init() -> void:
	duracion = 8.0
	clave = "lluvia_popups"

## Receives the spawner (spawn_por_event); null tolerated (API check without deps).
func configurar(spawner: Node) -> void:
	_spawner = spawner

func _al_iniciar() -> void:
	_acumulador = 0.0
	popups_llovidos = 0

func _al_procesar(delta: float) -> void:
	_acumulador += delta
	while _acumulador >= INTERVALO:
		_acumulador -= INTERVALO
		if _spawner != null and _spawner.has_method("spawn_por_event"):
			if _spawner.call("spawn_por_event", "popup", 1, true) > 0:
				popups_llovidos += 1