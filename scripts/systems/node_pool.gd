class_name PoolNodos
extends Node2D
## Pool de nodes pre-instanciados: nada de instantiate/free en caliente.
## Antes de entrar al árbol asignar `escena` y `tamano` (exportados en .tscn);
## en _ready() se instancian all las copias, ocultas y sin procesar.

@export var escena: PackedScene
@export_range(1, 1024) var tamano := 8

## Total de nodes del pool (constante tras _ready).
var total := 0
## Nodos en uso en este momento.
var active := 0

var _libres: Array[Node2D] = []
var _en_uso := {} # Node2D -> true

func _ready() -> void:
	if escena == null:
		push_error("PoolNodos: falta asignar la escena a pool_")
		return
	for i in tamano:
		var n: Node2D = escena.instantiate()
		n.set_process(false)
		n.set_process_unhandled_input(false)
		n.hide()
		add_child(n)
		_libres.append(n)
		total += 1

## Saca un node libre (devuelve Variant: quien llama conoce su type real);
## null si el pool está agotado.
func request():
	if _libres.is_empty():
		return null
	var n: Node2D = _libres.pop_back()
	_en_uso[n] = true
	active += 1
	n.show()
	n.set_process(true)
	return n

## Devuelve un node al pool. Idempotente: ignora nodes desconocidos o ya
## devueltos.
func return_(n: Node2D) -> void:
	if n == null or not _en_uso.has(n):
		return
	_en_uso.erase(n)
	active -= 1
	n.set_process(false)
	n.hide()
	_libres.append(n)

## Nodos en uso ahora (los usa el Pantallazo azul de T8 para congelarlos).
func nodes_in_use() -> Array[Node2D]:
	var result: Array[Node2D] = []
	for n in _en_uso.keys():
		result.append(n)
	return result