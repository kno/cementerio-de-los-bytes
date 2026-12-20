class_name Objetos
extends Node2D
## Objetos en el suelo (T8, S4): **Backup** (cura 30 % de la health máxima),
## **Defrag** (daña y aturde a los enemies en radius grande y kill la
## infección) y **Formatear** (daño en área alrededor del player).
##
## Aparecen cerca del player cada 60-90 s (máximo 3 a la vez); se recogen
## al tocarlos. Pulso de escala + brillo para legibilidad entre 300 enemies.
## Pool pre-instanciado (sin instantiate en caliente), misma disciplina que
## gems y enemies. Sembrado determinista vía grupo "world".

signal item_recogido(type: String, posicion: Vector2)

const TIME_ENTRE_MIN := 60.0 # segundos mínimo entre items
const TIME_ENTRE_MAX := 90.0 # segundos máximo entre items
const RADIO_SPAWN_MIN := 60.0 # cerca del player, sin caer encima
const RADIO_SPAWN_MAX := 110.0
const MAX_ACTIVOS := 3
const RADIO_RECOGIDA := 10.0 # recogida al tocar
const POOL := 8
const TIPOS := ["backup", "defrag", "formatear"]
const TEXTURAS := {
	"backup": "res://assets/sprites/item_backup.png",
	"defrag": "res://assets/sprites/item_defrag.png",
	"formatear": "res://assets/sprites/item_formatear.png",
}
## Efectos (la regla elegida está documentada en FASES.md/README).
const CURA_BACKUP := 0.30 # 30 % de la health máxima
const RADIO_DEFRAG := 90.0
const DANO_DEFRAG := 20.0
const ATURDIR_DEFRAG := 2.0
const RADIO_FORMATEAR := 55.0
const DANO_FORMATEAR := 35.0
## Reducción de infección (S5) de los items que limpian el sistema.
const REDUCCION_BACKUP := 20.0
const REDUCCION_DEFRAG := 10.0

var _player: Node2D
var _grid: SpatialGrid
var _rng := RandomNumberGenerator.new()
var _libres: Array[Node2D] = []
var _active: Array[Dictionary] = [] # {"n": Node2D, "type": String}
var _acumulador := 0.0
var _proximo := 75.0 # primer item a los ~75 s
var _t := 0.0

## Lo llama main.gd al configurar la run.
func configurar(player: Node2D, grid: SpatialGrid) -> void:
	_player = player
	_grid = grid

func _ready() -> void:
	add_to_group("world")
	_rng.randomize() # valor por defecto; la run lo siembra con seed()
	for i in POOL:
		var n := Node2D.new()
		var s := Sprite2D.new()
		n.add_child(s)
		n.hide()
		n.set_process(false) # el pulso lo gestiona este padre
		add_child(n)
		_libres.append(n)

## Lo llama GameState.new_run (grupo "world") con la seed de la
## run: el spawn de items es determinista en la simulación del check.
func reseed(seed: int) -> void:
	_rng.seed = seed + 404

## Items active (depuración y tools/check_project.gd).
func active() -> Array:
	return _active.duplicate()

func _process(delta: float) -> void:
	_t += delta
	if not GameState.jugando():
		return
	if _player == null or not is_instance_valid(_player):
		return
	# Pulso (escala + brillo) para legibilidad con 300 enemies en pantalla.
	for a in _active:
		var n: Node2D = a["n"]
		n.scale = Vector2.ONE * (1.0 + 0.18 * sin(_t * 5.0))
		(n.get_child(0) as Sprite2D).modulate.a = 0.75 + 0.25 * sin(_t * 5.0 + 1.0)
	# Spawn por time (cada 60-90 s, item aleatorio cerca del player).
	_acumulador += delta
	if _acumulador >= _proximo:
		_acumulador = 0.0
		_proximo = _rng.randf_range(TIME_ENTRE_MIN, TIME_ENTRE_MAX)
		if _active.size() < MAX_ACTIVOS:
			spawn_item("")
	# Recogida al tocar.
	var objetivo := _player.global_position
	for i in range(_active.size() - 1, -1, -1):
		var a: Dictionary = _active[i]
		var d2: float = (a["n"] as Node2D).global_position.distance_squared_to(objetivo)
		if d2 <= RADIO_RECOGIDA * RADIO_RECOGIDA:
			_recoger(i)

## Suelta un item de `type` ("" = aleatorio) en `pos` (INF = cerca del
## player). Devuelve el node (null si el pool está agotado).
func spawn_item(type: String, pos := Vector2.INF) -> Node2D:
	if _libres.is_empty():
		return null
	if type == "":
		type = TIPOS[_rng.randi() % TIPOS.size()]
	if pos == Vector2.INF:
		if _player == null or not is_instance_valid(_player):
			return null
		pos = _posicion_cerca()
	var n: Node2D = _libres.pop_back()
	(n.get_child(0) as Sprite2D).texture = load(TEXTURAS[type])
	n.global_position = pos
	n.scale = Vector2.ONE
	n.show()
	_active.append({"n": n, "type": type})
	return n

## Posición aleatoria cerca del player (ring 60-110 px).
func _posicion_cerca() -> Vector2:
	var ang := _rng.randf() * TAU
	var radius := _rng.randf_range(RADIO_SPAWN_MIN, RADIO_SPAWN_MAX)
	return _player.global_position + Vector2.from_angle(ang) * radius

## Recogido: aplica el efecto, sfx propio y número flotante con el name.
func _recoger(index: int) -> void:
	var a: Dictionary = _active[index]
	_active.remove_at(index)
	var n: Node2D = a["n"]
	var type: String = a["type"]
	n.hide()
	n.scale = Vector2.ONE
	_libres.append(n)
	item_recogido.emit(type, n.global_position)
	_apply(type, n.global_position)
	AudioManager.play_sfx(type, 3)

func _apply(type: String, pos: Vector2) -> void:
	match type:
		"backup":
			# Cura 30 % de la health máxima y kill la infección.
			if _player != null and is_instance_valid(_player) and _player.has_method("curar"):
				var max_health := float(_player.get("max_health"))
				_player.call("curar", max_health * CURA_BACKUP)
			GameState.reduce_infection(REDUCCION_BACKUP)
			_numero(pos, tr("OBJETO_BACKUP"), "curacion")
		"defrag":
			# Limpia: daña y aturde en radius grande; kill la infección.
			_danos_y_aturde(RADIO_DEFRAG, DANO_DEFRAG, ATURDIR_DEFRAG)
			GameState.reduce_infection(REDUCCION_DEFRAG)
			_numero(pos, tr("OBJETO_DEFRAG"), "normal")
		"formatear":
			# Daño en área alrededor del player.
			_danos_y_aturde(RADIO_FORMATEAR, DANO_FORMATEAR, 0.0)
			_numero(pos, tr("OBJETO_FORMATEAR"), "critico")

## Daño (y aturdimiento optional) a los enemies en radius del player, vía
## rejilla espacial (la misma que usan las weapons).
func _danos_y_aturde(radius: float, dano: float, aturdir: float) -> void:
	if _grid == null or _player == null or not is_instance_valid(_player):
		return
	for e in _grid.consultar_circulo(_player.global_position, radius):
		if e.has_method("receive_dano"):
			e.call("receive_dano", dano)
		if aturdir > 0.0 and e.has_method("aturdir"):
			e.call("aturdir", aturdir)

## Número flotante con el name del item (feedback de recogida).
func _numero(pos_world: Vector2, text: String, type: String) -> void:
	var numeros := get_tree().get_first_node_in_group("numeros")
	if numeros != null:
		numeros.display(pos_world, text, type)