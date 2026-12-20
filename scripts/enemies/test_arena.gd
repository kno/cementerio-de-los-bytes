extends Node2D
## Arena de desarrollo (T6): spawnea todos los tipos de enemy + el boss
## Kernel Corrupto para verlos sin pooling obligatorio (uso de desarrollo).
## NO conectada a main.tscn.
##
## Uso: open scenes/enemies/test_arena.tscn en el editor y ejecutar (F6), o:
##   godot --path /Volumes/Externo/survivor res://scenes/enemies/test_arena.tscn
## El player es invulnerable (gancho de prueba) para observarlos sin morir.

const TIME_LOTE := 2.5 # segundos entre lotes de refuerzo
const POR_TIPO := 24 # tamaño de cada pool
const INICIALES_POR_TIPO := 6

var _grid: SpatialGrid
var _player: CharacterBody2D
var _pools := {} # tipo -> PoolNodos
var _jefe: Node2D
var _temporizador := 0.0
var _lote := 0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	# La run en curso da estado JUGANDO (los enemies se procesan).
	GameState.new_run(-1)
	_grid = SpatialGrid.new()
	add_child(_grid)
	_player = load("res://scenes/player.tscn").instantiate()
	_player.global_position = Vector2(90.0, 160.0)
	add_child(_player)
	_player.set("invulnerable", true) # gancho de prueba: solo observación
	for tipo in ["worm", "trojan", "popup", "spam", "bug", "ransomware"]:
		var pool := PoolNodos.new()
		pool.name = "Pool_" + tipo
		# El Gusano es anterior a T6: su escena sigue en scenes/ (la usa main.tscn).
		var ruta := "res://scenes/worm.tscn" if tipo == "worm" else "res://scenes/enemies/%s.tscn" % tipo
		pool.escena = load(ruta)
		pool.tamano = POR_TIPO
		add_child(pool)
		_pools[tipo] = pool
	# El boss se instancia directamente (desarrollo; T7 decidirá poolarlo).
	_jefe = load("res://scenes/enemies/kernel_corrupt.tscn").instantiate()
	_jefe.global_position = Vector2(90.0, 50.0)
	add_child(_jefe)
	await get_tree().process_frame # los pools ya instanciaron sus copias
	for tipo in _pools:
		for i in INICIALES_POR_TIPO:
			_spaunear(tipo)
	_jefe.call("reset", _jefe.global_position, {"grid": _grid, "player": _player})

func _process(delta: float) -> void:
	_temporizador += delta
	if _temporizador < TIME_LOTE:
		return
	_temporizador = 0.0
	_lote += 1
	for tipo in _pools:
		for i in 4:
			_spaunear(tipo)
	if _lote % 3 == 0:
		_spaunear("trojan", true) # demo de miniboss élite

## Saca un nodo del pool y lo configura con las ESTADISTICAS del tipo.
func _spaunear(tipo: String, elite := false) -> void:
	var pool: PoolNodos = _pools.get(tipo)
	if pool == null or pool.activos >= pool.total:
		return
	var e: Node2D = pool.request()
	if e == null:
		return
	var est: Dictionary = load(_ruta_script_enemigo(tipo)) \
			.get_script_constant_map().get("ESTADISTICAS", {})
	e.call("reset", _pos_aleatoria(), {
		"health": est.get("health", 20.0),
		"speed": est.get("speed", 40.0),
		"dano_contacto": est.get("dano_contacto", 10.0),
		"grid": _grid,
		"player": _player,
		"pool": pool,
		"elite": elite,
	})

## Posición fuera del player, en anillo alrededor (como el spawner real).
func _pos_aleatoria() -> Vector2:
	var ang := _rng.randf() * TAU
	var radio := _rng.randf_range(70.0, 130.0)
	return _player.global_position + Vector2.from_angle(ang) * radio

func _ruta_script_enemigo(tipo: String) -> String:
	return "res://scripts/enemies/%s.gd" % tipo