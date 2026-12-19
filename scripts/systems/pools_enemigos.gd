class_name PoolsEnemigos
extends Node2D
## Pools de enemigos por tipo (T7, S7): cubren los 6 tipos del catálogo sin
## instanciar ni liberar nada en caliente. Cada tipo tiene su PoolNodos con un
## tamaño fijo; el total es constante tras _ready() (el check comprueba que el
## pool no crece con los 6 tipos).
##
## El spawner pide por tipo (`pedir("spam")`) y pasa el sub-pool concreto en
## stats["pool"] del reset: los enemigos se devuelven solos a su sub-pool al
## terminar su muerte. `activos` es la suma de los sub-pools (getter).

## Escenas de cada tipo (el Gusano es anterior a T6: sigue en scenes/).
const ESCENAS := {
	"gusano": "res://scenes/gusano.tscn",
	"troyano": "res://scenes/enemies/troyano.tscn",
	"popup": "res://scenes/enemies/popup.tscn",
	"spam": "res://scenes/enemies/spam.tscn",
	"bug": "res://scenes/enemies/bug.tscn",
	"ransomware": "res://scenes/enemies/ransomware.tscn",
}
## Tamaño de cada sub-pool (suma 320: el presupuesto de la Fase 1).
const TAMANOS := {
	"gusano": 120,
	"troyano": 24,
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
func pedir(tipo: String) -> Node2D:
	var pool: PoolNodos = _pools.get(tipo)
	if pool == null:
		return null
	return pool.pedir()

## Devuelve un nodo a su sub-pool (devoluciones externas; los enemigos se
## devuelven solos a su sub-pool al terminar la muerte, vía stats["pool"]).
func devolver(n: Node2D) -> void:
	if n == null:
		return
	for pool in _pools.values():
		if n.get_parent() == pool:
			pool.devolver(n)
			return

## Todos los enemigos activos (suma de sub-pools): los usa el Pantallazo
## azul (T8, S3) para congelarlos y tools/check_project.gd.
func enemigos_activos() -> Array[Node2D]:
	var resultado: Array[Node2D] = []
	for pool in _pools.values():
		resultado.append_array(pool.nodos_en_uso())
	return resultado