class_name Sorteo
extends RefCounted
## Sorteo determinista de las options del panel de subida de level (Fase 2,
## S7): la misma seed + los mismos equipos + la misma quarantine producen
## exactamente las mismas 3 options (Reintentar y pruebas lo apoyan).
##
## `generate(options)` recibe un Dictionary con:
##   seed:int, reintentos:int,
##   weapons:Array[{path,level,max_level}], passives:Array[{path,level,max_level}],
##   quarantine:Array[String], evolucion:String (path o ""),
##   max_weapons:int, max_passives:int,
##   all_weapons:Array[String], all_passives:Array[String]
## y devuelve hasta 3 Diccionarios {id, type, path}. La evolución (si existe)
## ocupa siempre el primer hueco; el resto se baraja con Fisher-Yates
## sembrado con seed + reintentos + estado del arsenal (ver _seed).
##
## Variedad (T5, S3): cuando hay al menos 3 categorías disponibles (weapon
## nueva, mejora de weapon, passive nuevo, mejora de passive), las options salen
## de categorías distintas; solo se rellena con repeticiones si no hay más
## variedad. Sigue siendo determinista por seed + reintentos.

const MAX_OPCIONES := 3
const SALTO_REINTENTO := 7919 # primo: separa las seeds de cada reintento

static func generate(options: Dictionary) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed(options)
	var quarantine: Array = options.get("quarantine", [])
	var weapons: Array = options.get("weapons", [])
	var passives: Array = options.get("passives", [])
	var max_weapons: int = int(options.get("max_weapons", 6))
	var max_passives: int = int(options.get("max_passives", 6))

	var evolucion_cand: Dictionary = {}
	var evo: String = str(options.get("evolucion", ""))
	if evo != "" and not quarantine.has("evolucion:" + evo):
		evolucion_cand = {"id": "evolucion:" + evo, "type": "evolucion", "path": evo}

	var resto: Array[Dictionary] = []
	# Armas nuevas (sólo si quedan huecos en el arsenal).
	if weapons.size() < max_weapons:
		for path in options.get("all_weapons", []):
			var id := "weapon:" + str(path)
			if _equipada(weapons, str(path)) or quarantine.has(id):
				continue
			resto.append({"id": id, "type": "weapon", "path": str(path)})
	# Subidas de level de weapon equipada.
	for a in weapons:
		var path := str(a.get("path", ""))
		var id := "weapon_level:" + path
		if int(a.get("level", 1)) < int(a.get("max_level", 5)) and not quarantine.has(id):
			resto.append({"id": id, "type": "weapon_level", "path": path})
	# Pasivos nuevos (sólo si quedan huecos).
	if passives.size() < max_passives:
		for path in options.get("all_passives", []):
			var id := "passive:" + str(path)
			if _equipado(passives, str(path)) or quarantine.has(id):
				continue
			resto.append({"id": id, "type": "passive", "path": str(path)})
	# Subidas de level de passive equipado.
	for p in passives:
		var path := str(p.get("path", ""))
		var id := "passive_level:" + path
		if int(p.get("level", 1)) < int(p.get("max_level", 5)) and not quarantine.has(id):
			resto.append({"id": id, "type": "passive_level", "path": path})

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
		var t: String = str(c.get("type", ""))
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

static func _equipada(lista: Array, path: String) -> bool:
	for a in lista:
		if str(a.get("path", "")) == path:
			return true
	return false

static func _equipado(lista: Array, path: String) -> bool:
	return _equipada(lista, path)

## Semilla determinista: seed de run + reintentos + estado del arsenal
## (paths y levels de equipos). El arsenal entra en la mezcla para que dos
## estados de equipo distintos diverjan: así una secuencia de elecciones
## repetidas no se estanca en la misma categoría. Se manhas el contrato de
## Fase 2: misma seed + mismos equipos + misma quarantine → mismas options.
static func _seed(options: Dictionary) -> int:
	var s: int = int(options.get("seed", 0)) + int(options.get("reintentos", 0)) * SALTO_REINTENTO
	for clave in ["weapons", "passives"]:
		for e in options.get(clave, []):
			s = (s * 1000003 + str(e.get("path", "")).hash() + int(e.get("level", 1)) * 31) & 0x7FFFFFFF
	return s