class_name Sobrecarga
extends EventoBase
## Sobrecarga (T8, S3): oleada rápida de Bug/Spam con aviso. Dos tandas
## caen en poco tiempo alrededor del jugador (las spawnea el spawner en el
## anillo normal de cámara). El aviso (banner + sfx) lo gestiona main.gd/HUD.

const RETARDO_SEGUNDA_OLEADA := 3.0 # segundos entre la primera y la segunda tanda
const OLEADA_INICIAL := {"bug": 4, "spam": 6}
const OLEADA_FINAL := {"bug": 3, "spam": 5}

var _spawner: Node
var _t_segunda := RETARDO_SEGUNDA_OLEADA
var _segunda_lanzada := false

func _init() -> void:
	duracion = 6.0
	clave = "sobrecarga"

## Recibe el spawner (spawn_por_evento); null tolerado (API check sin deps).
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

## Suelta una tanda del roster de la sobrecarga (Bug + Spam).
func _lanzar_oleada(oleada: Dictionary) -> void:
	if _spawner == null or not _spawner.has_method("spawn_por_evento"):
		return
	for tipo in oleada:
		_spawner.call("spawn_por_evento", str(tipo), int(oleada[tipo]))