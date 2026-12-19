class_name Objetos
extends Node2D
## Objetos en el suelo (T8, S4): **Backup** (cura 30 % de la vida máxima),
## **Defrag** (daña y aturde a los enemigos en radio grande y baja la
## infección) y **Formatear** (daño en área alrededor del jugador).
##
## Aparecen cerca del jugador cada 60-90 s (máximo 3 a la vez); se recogen
## al tocarlos. Pulso de escala + brillo para legibilidad entre 300 enemigos.
## Pool pre-instanciado (sin instantiate en caliente), misma disciplina que
## gemas y enemigos. Sembrado determinista vía grupo "mundo".

signal objeto_recogido(tipo: String, posicion: Vector2)

const TIEMPO_ENTRE_MIN := 60.0 # segundos mínimo entre objetos
const TIEMPO_ENTRE_MAX := 90.0 # segundos máximo entre objetos
const RADIO_SPAWN_MIN := 60.0 # cerca del jugador, sin caer encima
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
const CURA_BACKUP := 0.30 # 30 % de la vida máxima
const RADIO_DEFRAG := 90.0
const DANO_DEFRAG := 20.0
const ATURDIR_DEFRAG := 2.0
const RADIO_FORMATEAR := 55.0
const DANO_FORMATEAR := 35.0
## Reducción de infección (S5) de los objetos que limpian el sistema.
const REDUCCION_BACKUP := 20.0
const REDUCCION_DEFRAG := 10.0

var _jugador: Node2D
var _grid: SpatialGrid
var _rng := RandomNumberGenerator.new()
var _libres: Array[Node2D] = []
var _activos: Array[Dictionary] = [] # {"n": Node2D, "tipo": String}
var _acumulador := 0.0
var _proximo := 75.0 # primer objeto a los ~75 s
var _t := 0.0

## Lo llama main.gd al configurar la partida.
func configurar(jugador: Node2D, grid: SpatialGrid) -> void:
	_jugador = jugador
	_grid = grid

func _ready() -> void:
	add_to_group("mundo")
	_rng.randomize() # valor por defecto; la partida lo siembra con sembrar()
	for i in POOL:
		var n := Node2D.new()
		var s := Sprite2D.new()
		n.add_child(s)
		n.hide()
		n.set_process(false) # el pulso lo gestiona este padre
		add_child(n)
		_libres.append(n)

## Lo llama GameState.nueva_partida (grupo "mundo") con la semilla de la
## partida: el spawn de objetos es determinista en la simulación del check.
func sembrar(semilla: int) -> void:
	_rng.seed = semilla + 404

## Items activos (depuración y tools/check_project.gd).
func activos() -> Array:
	return _activos.duplicate()

func _process(delta: float) -> void:
	_t += delta
	if not GameState.jugando():
		return
	if _jugador == null or not is_instance_valid(_jugador):
		return
	# Pulso (escala + brillo) para legibilidad con 300 enemigos en pantalla.
	for a in _activos:
		var n: Node2D = a["n"]
		n.scale = Vector2.ONE * (1.0 + 0.18 * sin(_t * 5.0))
		(n.get_child(0) as Sprite2D).modulate.a = 0.75 + 0.25 * sin(_t * 5.0 + 1.0)
	# Spawn por tiempo (cada 60-90 s, item aleatorio cerca del jugador).
	_acumulador += delta
	if _acumulador >= _proximo:
		_acumulador = 0.0
		_proximo = _rng.randf_range(TIEMPO_ENTRE_MIN, TIEMPO_ENTRE_MAX)
		if _activos.size() < MAX_ACTIVOS:
			spawn_item("")
	# Recogida al tocar.
	var objetivo := _jugador.global_position
	for i in range(_activos.size() - 1, -1, -1):
		var a: Dictionary = _activos[i]
		var d2: float = (a["n"] as Node2D).global_position.distance_squared_to(objetivo)
		if d2 <= RADIO_RECOGIDA * RADIO_RECOGIDA:
			_recoger(i)

## Suelta un item de `tipo` ("" = aleatorio) en `pos` (INF = cerca del
## jugador). Devuelve el nodo (null si el pool está agotado).
func spawn_item(tipo: String, pos := Vector2.INF) -> Node2D:
	if _libres.is_empty():
		return null
	if tipo == "":
		tipo = TIPOS[_rng.randi() % TIPOS.size()]
	if pos == Vector2.INF:
		if _jugador == null or not is_instance_valid(_jugador):
			return null
		pos = _posicion_cerca()
	var n: Node2D = _libres.pop_back()
	(n.get_child(0) as Sprite2D).texture = load(TEXTURAS[tipo])
	n.global_position = pos
	n.scale = Vector2.ONE
	n.show()
	_activos.append({"n": n, "tipo": tipo})
	return n

## Posición aleatoria cerca del jugador (anillo 60-110 px).
func _posicion_cerca() -> Vector2:
	var ang := _rng.randf() * TAU
	var radio := _rng.randf_range(RADIO_SPAWN_MIN, RADIO_SPAWN_MAX)
	return _jugador.global_position + Vector2.from_angle(ang) * radio

## Recogido: aplica el efecto, sfx propio y número flotante con el nombre.
func _recoger(indice: int) -> void:
	var a: Dictionary = _activos[indice]
	_activos.remove_at(indice)
	var n: Node2D = a["n"]
	var tipo: String = a["tipo"]
	n.hide()
	n.scale = Vector2.ONE
	_libres.append(n)
	objeto_recogido.emit(tipo, n.global_position)
	_aplicar(tipo, n.global_position)
	AudioManager.play_sfx(tipo, 3)

func _aplicar(tipo: String, pos: Vector2) -> void:
	match tipo:
		"backup":
			# Cura 30 % de la vida máxima y baja la infección.
			if _jugador != null and is_instance_valid(_jugador) and _jugador.has_method("curar"):
				var vida_max := float(_jugador.get("vida_max"))
				_jugador.call("curar", vida_max * CURA_BACKUP)
			GameState.reducir_infeccion(REDUCCION_BACKUP)
			_numero(pos, tr("OBJETO_BACKUP"), "curacion")
		"defrag":
			# Limpia: daña y aturde en radio grande; baja la infección.
			_danos_y_aturde(RADIO_DEFRAG, DANO_DEFRAG, ATURDIR_DEFRAG)
			GameState.reducir_infeccion(REDUCCION_DEFRAG)
			_numero(pos, tr("OBJETO_DEFRAG"), "normal")
		"formatear":
			# Daño en área alrededor del jugador.
			_danos_y_aturde(RADIO_FORMATEAR, DANO_FORMATEAR, 0.0)
			_numero(pos, tr("OBJETO_FORMATEAR"), "critico")

## Daño (y aturdimiento opcional) a los enemigos en radio del jugador, vía
## rejilla espacial (la misma que usan las armas).
func _danos_y_aturde(radio: float, dano: float, aturdir: float) -> void:
	if _grid == null or _jugador == null or not is_instance_valid(_jugador):
		return
	for e in _grid.consultar_circulo(_jugador.global_position, radio):
		if e.has_method("recibir_dano"):
			e.call("recibir_dano", dano)
		if aturdir > 0.0 and e.has_method("aturdir"):
			e.call("aturdir", aturdir)

## Número flotante con el nombre del objeto (feedback de recogida).
func _numero(pos_mundo: Vector2, texto: String, tipo: String) -> void:
	var numeros := get_tree().get_first_node_in_group("numeros")
	if numeros != null:
		numeros.mostrar(pos_mundo, texto, tipo)