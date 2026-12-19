class_name SpatialGrid
extends Node
## Rejilla espacial (broad phase) para las consultas jugador<->enemigo y
## proyectil<->enemigo, sin depender del motor de física. Las entradas son
## nodos Node2D (Gusano). Las celdas miden tamano_celda px y se actualizan de
## forma incremental con mover() cuando la entrada se desplaza.

@export var tamano_celda := 24.0

var _celdas: Dictionary = {} # Vector2i -> Array[Node2D]
var _pos: Dictionary = {} # Node2D -> Vector2
var _celda_de: Dictionary = {} # Node2D -> Vector2i

func limpiar() -> void:
	_celdas.clear()
	_pos.clear()
	_celda_de.clear()

## Da de alta una entrada en su celda (ignora duplicados).
func registrar(e: Node2D) -> void:
	if _pos.has(e):
		return
	var c := _coord(e.global_position)
	_pos[e] = e.global_position
	_celda_de[e] = c
	_obtener(c).append(e)

func quitar(e: Node2D) -> void:
	if not _celda_de.has(e):
		return
	var c: Vector2i = _celda_de[e]
	var lista: Array = _celdas.get(c, [])
	lista.erase(e)
	if lista.is_empty():
		_celdas.erase(c)
	_celda_de.erase(e)
	_pos.erase(e)

## Llamar después de mover la entrada; sólo recalcula celda si cambió.
func mover(e: Node2D) -> void:
	if not _pos.has(e):
		return
	var p: Vector2 = e.global_position
	var c := _coord(p)
	if _celda_de[e] == c:
		_pos[e] = p
		return
	quitar(e)
	registrar(e)

## Entradas cuyo centro está a <= radio del punto center.
func consultar_circulo(center: Vector2, radio: float) -> Array[Node2D]:
	var resultado: Array[Node2D] = []
	var r2 := radio * radio
	var c0 := _coord(center - Vector2(radio, radio))
	var c1 := _coord(center + Vector2(radio, radio))
	for y in range(c0.y, c1.y + 1):
		for x in range(c0.x, c1.x + 1):
			var lista: Array = _celdas.get(Vector2i(x, y), [])
			for e in lista:
				if _pos[e].distance_squared_to(center) <= r2:
					resultado.append(e)
	return resultado

## La entrada más cercana a center dentro de radio (null si no hay ninguna).
func mas_cercano(center: Vector2, radio: float) -> Node2D:
	var mejor: Node2D = null
	var mejor_d2 := radio * radio
	for e in consultar_circulo(center, radio):
		var d2 := e.global_position.distance_squared_to(center)
		if d2 < mejor_d2:
			mejor_d2 = d2
			mejor = e
	return mejor

func _coord(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / tamano_celda), floori(p.y / tamano_celda))

func _obtener(c: Vector2i) -> Array:
	if not _celdas.has(c):
		_celdas[c] = []
	return _celdas[c]