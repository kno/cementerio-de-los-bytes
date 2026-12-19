extends Node2D
## Arena de desarrollo (T6): spawnea todos los tipos de enemigo + el jefe
## Kernel Corrupto para verlos sin pooling obligatorio (uso de desarrollo).
## NO conectada a main.tscn.
##
## Uso: abrir scenes/enemies/test_arena.tscn en el editor y ejecutar (F6), o:
##   godot --path /Volumes/Externo/survivor res://scenes/enemies/test_arena.tscn
## El jugador es invulnerable (gancho de prueba) para observarlos sin morir.

const TIEMPO_LOTE := 2.5 # segundos entre lotes de refuerzo
const POR_TIPO := 24 # tamaño de cada pool
const INICIALES_POR_TIPO := 6

var _grid: SpatialGrid
var _jugador: CharacterBody2D
var _pools := {} # tipo -> PoolNodos
var _jefe: Node2D
var _temporizador := 0.0
var _lote := 0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	# La partida en curso da estado JUGANDO (los enemigos se procesan).
	GameState.nueva_partida(-1)
	_grid = SpatialGrid.new()
	add_child(_grid)
	_jugador = load("res://scenes/player.tscn").instantiate()
	_jugador.global_position = Vector2(90.0, 160.0)
	add_child(_jugador)
	_jugador.set("invulnerable", true) # gancho de prueba: solo observación
	for tipo in ["gusano", "troyano", "popup", "spam", "bug", "ransomware"]:
		var pool := PoolNodos.new()
		pool.name = "Pool_" + tipo
		# El Gusano es anterior a T6: su escena sigue en scenes/ (la usa main.tscn).
		var ruta := "res://scenes/gusano.tscn" if tipo == "gusano" else "res://scenes/enemies/%s.tscn" % tipo
		pool.escena = load(ruta)
		pool.tamano = POR_TIPO
		add_child(pool)
		_pools[tipo] = pool
	# El jefe se instancia directamente (desarrollo; T7 decidirá poolarlo).
	_jefe = load("res://scenes/enemies/kernel_corrupto.tscn").instantiate()
	_jefe.global_position = Vector2(90.0, 50.0)
	add_child(_jefe)
	await get_tree().process_frame # los pools ya instanciaron sus copias
	for tipo in _pools:
		for i in INICIALES_POR_TIPO:
			_spaunear(tipo)
	_jefe.call("reset", _jefe.global_position, {"grid": _grid, "jugador": _jugador})

func _process(delta: float) -> void:
	_temporizador += delta
	if _temporizador < TIEMPO_LOTE:
		return
	_temporizador = 0.0
	_lote += 1
	for tipo in _pools:
		for i in 4:
			_spaunear(tipo)
	if _lote % 3 == 0:
		_spaunear("troyano", true) # demo de miniboss élite

## Saca un nodo del pool y lo configura con las ESTADISTICAS del tipo.
func _spaunear(tipo: String, elite := false) -> void:
	var pool: PoolNodos = _pools.get(tipo)
	if pool == null or pool.activos >= pool.total:
		return
	var e: Node2D = pool.pedir()
	if e == null:
		return
	var est: Dictionary = load(_ruta_script_enemigo(tipo)) \
			.get_script_constant_map().get("ESTADISTICAS", {})
	e.call("reset", _pos_aleatoria(), {
		"vida": est.get("vida", 20.0),
		"velocidad": est.get("velocidad", 40.0),
		"dano_contacto": est.get("dano_contacto", 10.0),
		"grid": _grid,
		"jugador": _jugador,
		"pool": pool,
		"elite": elite,
	})

## Posición fuera del jugador, en anillo alrededor (como el spawner real).
func _pos_aleatoria() -> Vector2:
	var ang := _rng.randf() * TAU
	var radio := _rng.randf_range(70.0, 130.0)
	return _jugador.global_position + Vector2.from_angle(ang) * radio

func _ruta_script_enemigo(tipo: String) -> String:
	return "res://scripts/enemies/%s.gd" % tipo