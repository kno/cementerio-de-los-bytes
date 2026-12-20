extends Node2D
## Development arena (T6): spawns all enemy types + the Kernel Corrupt
## boss to view them without mandatory pooling (development use).
## NOT connected to main.tscn.
##
## Usage: open scenes/enemies/test_arena.tscn in the editor and run (F6), or:
##   godot --path /Volumes/Externo/survivor res://scenes/enemies/test_arena.tscn
## The player is invulnerable (test hook) to observe them without dying.

const TIME_LOTE := 2.5 # seconds between reinforcement batches
const POR_TIPO := 24 # tamaño de cada pool
const INICIALES_POR_TIPO := 6

var _grid: SpatialGrid
var _player: CharacterBody2D
var _pools := {} # type -> NodePool
var _boss: Node2D
var _temporizador := 0.0
var _lote := 0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	# The run in progress gives JUGANDO state (enemies get processed).
	GameState.new_run(-1)
	_grid = SpatialGrid.new()
	add_child(_grid)
	_player = load("res://scenes/player.tscn").instantiate()
	_player.global_position = Vector2(90.0, 160.0)
	add_child(_player)
	_player.set("invulnerable", true) # test hook: observation only
	for type in ["worm", "trojan", "popup", "spam", "bug", "ransomware"]:
		var pool := NodePool.new()
		pool.name = "Pool_" + type
		# The Worm predates T6: its scene stays in scenes/ (main.tscn uses it).
		var path := "res://scenes/worm.tscn" if type == "worm" else "res://scenes/enemies/%s.tscn" % type
		pool.escena = load(path)
		pool.tamano = POR_TIPO
		add_child(pool)
		_pools[type] = pool
	# The boss is instantiated directly (development; T7 will decide pool_).
	_boss = load("res://scenes/enemies/kernel_corrupt.tscn").instantiate()
	_boss.global_position = Vector2(90.0, 50.0)
	add_child(_boss)
	await get_tree().process_frame # the pools already instantiated their copies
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
		_spaunear("trojan", true) # elite miniboss demo

## Takes a node from the pool and configures it with the type's ESTADISTICAS.
func _spaunear(type: String, elite := false) -> void:
	var pool: NodePool = _pools.get(type)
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

## Position away from the player, in a ring around (like the real spawner).
func _pos_aleatoria() -> Vector2:
	var ang := _rng.randf() * TAU
	var radius := _rng.randf_range(70.0, 130.0)
	return _player.global_position + Vector2.from_angle(ang) * radius

func _path_script_enemy(type: String) -> String:
	return "res://scripts/enemies/%s.gd" % type