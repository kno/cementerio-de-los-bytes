class_name EnemyPools
extends Node2D
## Per-type enemy pools (T7, S7): cover the 6 catalog types without
## instantiating or freeing anything in hot paths. Each type has its NodePool
## with a fixed size; the total is constant after _ready() (the check verifies
## the pool does not grow with the 6 types).
##
## The spawner requests per type (`request("spam")`) and passes the concrete
## sub-pool in the reset's stats["pool"]: enemies return by themselves to their
## sub-pool when their death ends. `active` is the sum of sub-pools (getter).

## Scenes of each type (the Worm predates T6: it stays in scenes/).
const ESCENAS := {
	"worm": "res://scenes/worm.tscn",
	"trojan": "res://scenes/enemies/trojan.tscn",
	"popup": "res://scenes/enemies/popup.tscn",
	"spam": "res://scenes/enemies/spam.tscn",
	"bug": "res://scenes/enemies/bug.tscn",
	"ransomware": "res://scenes/enemies/ransomware.tscn",
}
## Size of each sub-pool (sums 320: the Phase 1 budget).
const TAMANOS := {
	"worm": 120,
	"trojan": 24,
	"popup": 48,
	"spam": 96,
	"bug": 24,
	"ransomware": 8,
}

## Total nodes of all sub-pools (constant after _ready).
var total := 0
## Current active population (sum of sub-pools; getter).
var active: int:
	get:
		var t := 0
		for p in _pools.values():
			t += int(p.active)
		return t

var _pools := {} # type -> NodePool

func _ready() -> void:
	for type in ESCENAS:
		var pool := NodePool.new()
		pool.name = "Pool_" + str(type)
		pool.escena = load(ESCENAS[type])
		pool.tamano = int(TAMANOS[type])
		add_child(pool)
		_pools[type] = pool
		total += int(pool.total)

## Types covered by the pools (the check verifies the 6 of the catalog).
func types() -> Array:
	return _pools.keys()

## Free node of the type pool (null if that type is exhausted).
func request(type: String) -> Node2D:
	var pool: NodePool = _pools.get(type)
	if pool == null:
		return null
	return pool.request()

## Returns a node to its sub-pool (external returns; enemies return by
## themselves to their sub-pool when the death ends, via stats["pool"]).
func return_(n: Node2D) -> void:
	if n == null:
		return
	for pool in _pools.values():
		if n.get_parent() == pool:
			pool.return_(n)
			return

## All active enemies (sum of sub-pools): used by the Blue screen
## (T8, S3) to freeze them and by tools/check_project.gd.
func enemies_active() -> Array[Node2D]:
	var result: Array[Node2D] = []
	for pool in _pools.values():
		result.append_array(pool.nodes_in_use())
	return result