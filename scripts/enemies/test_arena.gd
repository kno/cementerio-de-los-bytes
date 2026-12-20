extends Node2D
## Arena de desarrollo (T6): spawnea all los types de enemy + el boss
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
var _pools := {} # type -> PoolNodos
var _boss: Node2D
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
	for type in ["worm", "trojan", "popup", "spam", "bug", "ransomware"]:
		var pool := PoolNodos.new()
		pool.name = "Pool_" + type
		# El Gusano es anterior a T6: su escena sigue en scenes/ (la usa main.tscn).
		var path := "res://scenes/worm.tscn" if type == "worm" else "res://scenes/enemies/%s.tscn" % type
		pool.escena = load(path)
		pool.tamano = POR_TIPO
		add_child(pool)
		_pools[type] = pool
	# El boss se instancia directamente (desarrollo; T7 decidirá pool_).
	_boss = load("res://scenes/enemies/kernel_corrupt.tscn").instantiate()
	_boss.global_position = Vector2(90.0, 50.0)
	add_child(_boss)
	await get_tree().process_frame # los pools ya instanciaron sus copias
	for type in _pools:
		for i in INICIALES_POR_TIPO:
			_spaunear(type)
	_boss.call("reset", _boss.global_position, {"grid": _grid, "player": _player})

func _process(delta: float) -> void:
	_temporizador += delta
	if _temporizador < TIME_LOTE:
		return
	_temporizador = 0.0
	_lote += 1
	for type in _pools:
		for i in 4:
			_spaunear(type)
	if _lote % 3 == 0:
		_spaunear("trojan", true) # demo de miniboss élite

## Saca un node del pool y lo configura con las ESTADISTICAS del type.
func _spaunear(type: String, elite := false) -> void:
	var pool: PoolNodos = _pools.get(type)
	if pool == null or pool.active >= pool.total:
		return
	var e: Node2D = pool.request()
	if e == null:
		return
	var est: Dictionary = load(_path_script_enemy(type)) \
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

## Posición fuera del player, en ring alrededor (como el spawner real).
func _pos_aleatoria() -> Vector2:
	var ang := _rng.randf() * TAU
	var radius := _rng.randf_range(70.0, 130.0)
	return _player.global_position + Vector2.from_angle(ang) * radius

func _path_script_enemy(type: String) -> String:
	return "res://scripts/enemies/%s.gd" % type