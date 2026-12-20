class_name PoolsEnemigos
extends Node2D
## Pools de enemies por tipo (T7, S7): cubren los 6 tipos del catálogo sin
## instanciar ni liberar nada en caliente. Cada tipo tiene su PoolNodos con un
## tamaño fijo; el total es constante tras _ready() (el check comprueba que el
## pool no crece con los 6 tipos).
##
## El spawner pide por tipo (`request("spam")`) y pasa el sub-pool concreto en
## stats["pool"] del reset: los enemies se devuelven solos a su sub-pool al
## terminar su death. `activos` es la suma de los sub-pools (getter).

## Escenas de cada tipo (el Gusano es anterior a T6: sigue en scenes/).
const ESCENAS := {
	"worm": "res://scenes/worm.tscn",
	"trojan": "res://scenes/enemies/trojan.tscn",
	"popup": "res://scenes/enemies/popup.tscn",
	"spam": "res://scenes/enemies/spam.tscn",
	"bug": "res://scenes/enemies/bug.tscn",
	"ransomware": "res://scenes/enemies/ransomware.tscn",
}
## Tamaño de cada sub-pool (suma 320: el presupuesto de la Fase 1).
const TAMANOS := {
	"worm": 120,
	"trojan": 24,
	"popup": 48,
	"spam": 96,
	"bug": 24,
	"ransomware": 8,
}

## Total de nodos de todos los sub-pools (constante tras _ready).
var total := 0
## Población activa actual (suma de sub-pools; getter).
var activos: int:
	get:
		var t := 0
		for p in _pools.values():
			t += int(p.activos)
		return t

var _pools := {} # tipo -> PoolNodos

func _ready() -> void:
	for tipo in ESCENAS:
		var pool := PoolNodos.new()
		pool.name = "Pool_" + str(tipo)
		pool.escena = load(ESCENAS[tipo])
		pool.tamano = int(TAMANOS[tipo])
		add_child(pool)
		_pools[tipo] = pool
		total += int(pool.total)

## Tipos cubiertos por los pools (el check verifica los 6 del catálogo).
func tipos() -> Array:
	return _pools.keys()

## Nodo libre del pool del tipo (null si ese tipo está agotado).
func request(tipo: String) -> Node2D:
	var pool: PoolNodos = _pools.get(tipo)
	if pool == null:
		return null
	return pool.request()

## Devuelve un nodo a su sub-pool (devoluciones externas; los enemies se
## devuelven solos a su sub-pool al terminar la death, vía stats["pool"]).
func return_(n: Node2D) -> void:
	if n == null:
		return
	for pool in _pools.values():
		if n.get_parent() == pool:
			pool.return_(n)
			return

## Todos los enemies activos (suma de sub-pools): los usa el Pantallazo
## azul (T8, S3) para congelarlos y tools/check_project.gd.
func enemies_activos() -> Array[Node2D]:
	var result: Array[Node2D] = []
	for pool in _pools.values():
		result.append_array(pool.nodos_en_uso())
	return result