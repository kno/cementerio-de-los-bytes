class_name Roll
extends RefCounted
## Deterministic roll of the level-up panel options (Phase 2,
## S7): the same seed + the same loadout + the same quarantine produce
## exactly the same 3 options (Retry and tests rely on it).
##
## `generate(options)` receives a Dictionary with:
##   seed:int, reintentos:int,
##   weapons:Array[{path,level,max_level}], passives:Array[{path,level,max_level}],
##   quarantine:Array[String], evolucion:String (path o ""),
##   max_weapons:int, max_passives:int,
##   all_weapons:Array[String], all_passives:Array[String]
## y devuelve hasta 3 Diccionarios {id, type, path}. La evolución (si existe)
## always takes the first slot; the rest is shuffled with Fisher-Yates
## seeded with seed + retries + arsenal state (see _seed).
##
## Variety (T5, S3): when at least 3 categories are available (new weapon,
## weapon upgrade, new passive, passive upgrade), the options come from
## distinct categories; it is only filled with repetitions if there is no more
## variety. It stays deterministic by seed + retries.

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
	# New weapons (only if slots remain in the arsenal).
	if weapons.size() < max_weapons:
		for path in options.get("all_weapons", []):
			var id := "weapon:" + str(path)
			if _equipada(weapons, str(path)) or quarantine.has(id):
				continue
			resto.append({"id": id, "type": "weapon", "path": str(path)})
	# Level-ups of an equipped weapon.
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
	# Level-ups of an equipped passive.
	for p in passives:
		var path := str(p.get("path", ""))
		var id := "passive_level:" + path
		if int(p.get("level", 1)) < int(p.get("max_level", 5)) and not quarantine.has(id):
			resto.append({"id": id, "type": "passive_level", "path": path})

	# Deterministic shuffle (Fisher-Yates with the seeded rng).
	for i in range(resto.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp: Dictionary = resto[i]
		resto[i] = resto[j]
		resto[j] = tmp

	var result: Array[Dictionary] = []
	if not evolucion_cand.is_empty():
		result.append(evolucion_cand)
	var slots: int = MAX_OPCIONES - result.size()
	# Category variety (T5, S3): first pass with one option per
	# category (distinct categories whenever there is variety); second pass
	# fills with the leftovers (repetitions only if there is no more variety).
	var por_categoria: Dictionary = {}
	var categorias: Array = []
	for c in resto:
		var t: String = str(c.get("type", ""))
		if not por_categoria.has(t):
			por_categoria[t] = []
			categorias.append(t)
		por_categoria[t].append(c)
	# Deterministic order of the categories (same seeded rng).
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

## Deterministic seed: run seed + retries + arsenal state
## (paths and levels of the loadout). The arsenal enters the mix so that two
## estados de equipo distintos diverjan: así una secuencia de elecciones
## repetidas no se estanca en la misma categoría. Se manhas el contrato de
## Fase 2: misma seed + mismos equipos + misma quarantine → mismas options.
static func _seed(options: Dictionary) -> int:
	var s: int = int(options.get("seed", 0)) + int(options.get("reintentos", 0)) * SALTO_REINTENTO
	for clave in ["weapons", "passives"]:
		for e in options.get(clave, []):
			s = (s * 1000003 + str(e.get("path", "")).hash() + int(e.get("level", 1)) * 31) & 0x7FFFFFFF
	return s