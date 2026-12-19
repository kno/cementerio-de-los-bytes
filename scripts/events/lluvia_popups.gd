class_name LluviaPopups
extends EventoBase
## Lluvia de popups (T8, S3): durante X segundos caen Popups desde arriba de
## la cámara (el spawner los aparece sobre la cabeza del jugador, con
## dispersión horizontal; después persiguen como cualquier enemigo). El aviso
## visual/sonoro (banner + sfx + ducking) lo gestiona main.gd/HUD al disparar
## el evento; aquí sólo está el efecto de spawn.

const INTERVALO := 0.7 # segundos entre popups
const DISPERSION_X := 90.0 # dispersión horizontal alrededor del jugador

var _spawner: Node
var _acumulador := 0.0
## Popups soltados durante esta activación (depuración y comprobaciones).
var popups_llovidos := 0

func _init() -> void:
	duracion = 8.0
	clave = "lluvia_popups"

## Recibe el spawner (spawn_por_evento); null tolerado (API check sin deps).
func configurar(spawner: Node) -> void:
	_spawner = spawner

func _al_iniciar() -> void:
	_acumulador = 0.0
	popups_llovidos = 0

func _al_procesar(delta: float) -> void:
	_acumulador += delta
	while _acumulador >= INTERVALO:
		_acumulador -= INTERVALO
		if _spawner != null and _spawner.has_method("spawn_por_evento"):
			if _spawner.call("spawn_por_evento", "popup", 1, true) > 0:
				popups_llovidos += 1