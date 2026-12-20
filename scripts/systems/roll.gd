class_name Sorteo
extends RefCounted
## Sorteo determinista de las opciones del panel de subida de level (Fase 2,
## S7): la misma semilla + los mismos equipos + la misma quarantine producen
## exactamente las mismas 3 opciones (Reintentar y pruebas lo apoyan).
##
## `generate(opciones)` recibe un Dictionary con:
##   semilla:int, reintentos:int,
##   weapons:Array[{ruta,level,max_level}], passives:Array[{ruta,level,max_level}],
##   quarantine:Array[String], evolucion:String (ruta o ""),
##   max_armas:int, max_pasivos:int,
##   todas_armas:Array[String], todos_pasivos:Array[String]
## y devuelve hasta 3 Diccionarios {id, tipo, ruta}. La evolución (si existe)
## ocupa siempre el primer hueco; el resto se baraja con Fisher-Yates
## sembrado con semilla + reintentos + estado del arsenal (ver _semilla).
##
## Variedad (T5, S3): cuando hay al menos 3 categorías disponibles (weapon
## nueva, mejora de weapon, passive nuevo, mejora de passive), las opciones salen
## de categorías distintas; solo se rellena con repeticiones si no hay más
## variedad. Sigue siendo determinista por semilla + reintentos.

const MAX_OPCIONES := 3
const SALTO_REINTENTO := 7919 # primo: separa las semillas de cada reintento

static func generate(opciones: Dictionary) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = _semilla(opciones)
	var quarantine: Array = opciones.get("quarantine", [])
	var weapons: Array = opciones.get("weapons", [])
	var passives: Array = opciones.get("passives", [])
	var max_armas: int = int(opciones.get("max_armas", 6))
	var max_pasivos: int = int(opciones.get("max_pasivos", 6))

	var evolucion_cand: Dictionary = {}
	var evo: String = str(opciones.get("evolucion", ""))
	if evo != "" and not quarantine.has("evolucion:" + evo):
		evolucion_cand = {"id": "evolucion:" + evo, "tipo": "evolucion", "ruta": evo}

	var resto: Array[Dictionary] = []
	# Armas nuevas (sólo si quedan huecos en el arsenal).
	if weapons.size() < max_armas:
		for ruta in opciones.get("todas_armas", []):
			var id := "weapon:" + str(ruta)
			if _equipada(weapons, str(ruta)) or quarantine.has(id):
				continue
			resto.append({"id": id, "tipo": "weapon", "ruta": str(ruta)})
	# Subidas de level de weapon equipada.
	for a in weapons:
		var ruta := str(a.get("ruta", ""))
		var id := "weapon_level:" + ruta
		if int(a.get("level", 1)) < int(a.get("max_level", 5)) and not quarantine.has(id):
			resto.append({"id": id, "tipo": "weapon_level", "ruta": ruta})
	# Pasivos nuevos (sólo si quedan huecos).
	if passives.size() < max_pasivos:
		for ruta in opciones.get("todos_pasivos", []):
			var id := "passive:" + str(ruta)
			if _equipado(passives, str(ruta)) or quarantine.has(id):
				continue
			resto.append({"id": id, "tipo": "passive", "ruta": str(ruta)})
	# Subidas de level de passive equipado.
	for p in passives:
		var ruta := str(p.get("ruta", ""))
		var id := "passive_nivel:" + ruta
		if int(p.get("level", 1)) < int(p.get("max_level", 5)) and not quarantine.has(id):
			resto.append({"id": id, "tipo": "passive_nivel", "ruta": ruta})

	# Barajado determinista (Fisher-Yates con el rng sembrado).
	for i in range(resto.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp: Dictionary = resto[i]
		resto[i] = resto[j]
		resto[j] = tmp

	var result: Array[Dictionary] = []
	if not evolucion_cand.is_empty():
		result.append(evolucion_cand)
	var slots: int = MAX_OPCIONES - result.size()
	# Variedad de categorías (T5, S3): primera pasada con una opción por
	# categoría (categorías distintas en cuanto haya variedad); segunda pasada
	# rellena con los sobrantes (repeticiones solo si no hay más variedad).
	var por_categoria: Dictionary = {}
	var categorias: Array = []
	for c in resto:
		var t: String = str(c.get("tipo", ""))
		if not por_categoria.has(t):
			por_categoria[t] = []
			categorias.append(t)
		por_categoria[t].append(c)
	# Orden determinista de las categorías (mismo rng sembrado).
	for i in range(categorias.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp_c = categorias[i]
		categorias[i] = categorias[j]
		categorias[j] = tmp_c
	for t in categorias:
		if slots <= 0:
			break
		var lista: Array = por_categoria[t]
		if lista.is_empty():
			continue
		result.append(lista.pop_back())
		slots -= 1
	var sobrantes: Array[Dictionary] = []
	for t in categorias:
		for c in por_categoria[t]:
			sobrantes.append(c)
	for i in range(mini(slots, sobrantes.size())):
		result.append(sobrantes[i])
	return result

static func _equipada(lista: Array, ruta: String) -> bool:
	for a in lista:
		if str(a.get("ruta", "")) == ruta:
			return true
	return false

static func _equipado(lista: Array, ruta: String) -> bool:
	return _equipada(lista, ruta)

## Semilla determinista: semilla de run + reintentos + estado del arsenal
## (rutas y levels de equipos). El arsenal entra en la mezcla para que dos
## estados de equipo distintos diverjan: así una secuencia de elecciones
## repetidas no se estanca en la misma categoría. Se mantiene el contrato de
## Fase 2: misma semilla + mismos equipos + misma quarantine → mismas opciones.
static func _semilla(opciones: Dictionary) -> int:
	var s: int = int(opciones.get("semilla", 0)) + int(opciones.get("reintentos", 0)) * SALTO_REINTENTO
	for clave in ["weapons", "passives"]:
		for e in opciones.get(clave, []):
			s = (s * 1000003 + str(e.get("ruta", "")).hash() + int(e.get("level", 1)) * 31) & 0x7FFFFFFF
	return s