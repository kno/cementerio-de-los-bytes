class_name Overload
extends EventBase
## Overload (T8, S3): fast Bug/Spam wave with notice. Two batches
## fall in little time around the player (spawned by the spawner in the
## normal camera ring). The notice (banner + sfx) is managed by main.gd/HUD.

const RETARDO_SEGUNDA_OLEADA := 3.0 # segundos entre la primera y la segunda tanda
const OLEADA_INICIAL := {"bug": 4, "spam": 6}
const OLEADA_FINAL := {"bug": 3, "spam": 5}

var _spawner: Node
var _t_segunda := RETARDO_SEGUNDA_OLEADA
var _segunda_lanzada := false

func _init() -> void:
	duracion = 6.0
	clave = "sobrecarga"

## Receives the spawner (spawn_por_event); null tolerated (API check without deps).
func configurar(spawner: Node) -> void:
	_spawner = spawner

func _al_iniciar() -> void:
	_t_segunda = RETARDO_SEGUNDA_OLEADA
	_segunda_lanzada = false
	_lanzar_oleada(OLEADA_INICIAL)

func _al_procesar(delta: float) -> void:
	if _segunda_lanzada:
		return
	_t_segunda -= delta
	if _t_segunda <= 0.0:
		_segunda_lanzada = true
		_lanzar_oleada(OLEADA_FINAL)

## Drops one batch of the overload roster (Bug + Spam).
func _lanzar_oleada(oleada: Dictionary) -> void:
	if _spawner == null or not _spawner.has_method("spawn_por_event"):
		return
	for type in oleada:
		_spawner.call("spawn_por_event", str(type), int(oleada[type]))