class_name PoolNodos
extends Node2D
## Pool de nodos pre-instanciados: nada de instantiate/free en caliente.
## Antes de entrar al árbol asignar `escena` y `tamano` (exportados en .tscn);
## en _ready() se instancian todas las copias, ocultas y sin procesar.

@export var escena: PackedScene
@export_range(1, 1024) var tamano := 8

## Total de nodos del pool (constante tras _ready).
var total := 0
## Nodos en uso en este momento.
var activos := 0

var _libres: Array[Node2D] = []
var _en_uso := {} # Node2D -> true

func _ready() -> void:
	if escena == null:
		push_error("PoolNodos: falta asignar la escena a poolear")
		return
	for i in tamano:
		var n: Node2D = escena.instantiate()
		n.set_process(false)
		n.set_process_unhandled_input(false)
		n.hide()
		add_child(n)
		_libres.append(n)
		total += 1

## Saca un nodo libre (devuelve Variant: quien llama conoce su tipo real);
## null si el pool está agotado.
func pedir():
	if _libres.is_empty():
		return null
	var n: Node2D = _libres.pop_back()
	_en_uso[n] = true
	activos += 1
	n.show()
	n.set_process(true)
	return n

## Devuelve un nodo al pool. Idempotente: ignora nodos desconocidos o ya
## devueltos.
func devolver(n: Node2D) -> void:
	if n == null or not _en_uso.has(n):
		return
	_en_uso.erase(n)
	activos -= 1
	n.set_process(false)
	n.hide()
	_libres.append(n)

## Nodos en uso ahora (los usa el Pantallazo azul de T8 para congelarlos).
func nodos_en_uso() -> Array[Node2D]:
	var resultado: Array[Node2D] = []
	for n in _en_uso.keys():
		resultado.append(n)
	return resultado