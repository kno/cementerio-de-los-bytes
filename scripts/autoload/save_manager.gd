extends Node
## Saved to user://save.json with FileAccess: volumes, settings and campaign
## progress (T7): crypto-bits, unlocked stages and best result per stage.
## The shop (Control Panel) is phase 4.

signal loaded
signal saved

const RUTA := "user://save.json"
## Number of campaign stages (see scripts/systems/stages.gd).
const ETAPAS := 5

## Default values; load_data() merges them with what is saved.
var data := {
	"volumes": {"Master": 1.0, "Música": 0.8, "SFX": 0.8, "UI": 0.8},
	"settings": {"locale": "es", "vibration": true, "efectos_visual": true},
	"crypto_bits": 0,
	"shop_levels": {},
	"character": "sentinel",
	"characters_unlocked": ["sentinel"],
	"achievements": [],
	"version": 1,
	"stage_unlocked": [true, false, false, false, false],
	"best_result": [[], [], [], [], []],
}

func _ready() -> void:
	load_data()

func load_data() -> void:
	if FileAccess.file_exists(RUTA):
		var f := FileAccess.open(RUTA, FileAccess.READ)
		if f:
			var parsed = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_fusionar(data, parsed)
	# Language: ES by default unless a preference is saved.
	TranslationServer.set_locale(str(data["settings"]["locale"]))
	loaded.emit()

func save_data() -> void:
	var f := FileAccess.open(RUTA, FileAccess.WRITE)
	if f == null:
		push_warning("SaveManager: could not write %s (error %d)" % [RUTA, FileAccess.get_open_error()])
		return
	f.store_string(JSON.stringify(data, "\t"))
	saved.emit()

func get_volume(bus: String) -> float:
	return float(data["volumes"].get(bus, 1.0))

func set_volume(bus: String, valor: float) -> void:
	data["volumes"][bus] = clampf(valor, 0.0, 1.0)

func get_setting(clave: String, defecto = null):
	return data["settings"].get(clave, defecto)

func set_setting(clave: String, valor) -> void:
	data["settings"][clave] = valor

## Recursive merge: only accepts keys already known and of the same type.
func _fusionar(destino: Dictionary, origin: Dictionary) -> void:
	for k in origin:
		if not destino.has(k):
			continue
		if destino[k] is Dictionary and origin[k] is Dictionary:
			_fusionar(destino[k], origin[k])
		elif typeof(destino[k]) == typeof(origin[k]) or (destino[k] is float and origin[k] is int):
			destino[k] = origin[k]

# --- Campaign progress (T7, S8) ----------------------------------------------

## Crypto-bits accumulated across runs (the shop is phase 4).
func get_crypto_bits() -> int:
	return int(data.get("crypto_bits", 0))

func add_crypto_bits(cantidad: int) -> void:
	data["crypto_bits"] = maxi(0, get_crypto_bits() + cantidad)
	save_data()

## True if stage `index` is unlocked (progressive unlocking).
func stage_unlocked(index: int) -> bool:
	var arr: Array = data.get("stage_unlocked", [])
	if index < 0 or index >= arr.size():
		return false
	return bool(arr[index])

func unlock_stage(index: int) -> void:
	var arr: Array = data.get("stage_unlocked", [])
	if index < 0 or index >= arr.size() or bool(arr[index]):
		return
	arr[index] = true
	save_data()

## Best result for stage `index`: [kills, time_seg, level, victory,
## crypto] or an empty Array if never played.
func get_best_result(index: int) -> Array:
	var arr: Array = data.get("best_result", [])
	if index < 0 or index >= arr.size():
		return []
	var entrada: Array = arr[index]
	return entrada if not entrada.is_empty() else []

## Saves the result if better than the previous one: first victory, then
## more kills (tie: the faster one).
func register_result(index: int, result: Dictionary) -> void:
	var arr: Array = data.get("best_result", [])
	if index < 0 or index >= arr.size():
		return
	var nueva := [
		int(result.get("kills", 0)),
		float(result.get("time_sec", 0.0)),
		int(result.get("level", 1)),
		bool(result.get("victoria", false)),
		int(result.get("crypto", 0)),
	]
	var anterior: Array = arr[index]
	if anterior.is_empty() or _es_mejor(nueva, anterior):
		arr[index] = nueva
		save_data()

func _es_mejor(nuevo: Array, viejo: Array) -> bool:
	if bool(nuevo[3]) != bool(viejo[3]):
		return bool(nuevo[3])
	if int(nuevo[0]) != int(viejo[0]):
		return int(nuevo[0]) > int(viejo[0])
	return float(nuevo[1]) < float(viejo[1])


# --- Permanent upgrades (Phase 4, T16) -----------------------------------------

## Purchased level of upgrade `id` (0 when never bought).
func get_shop_level(id: String) -> int:
	var arr: Dictionary = data.get("shop_levels", {})
	return int(arr.get(id, 0))

## Cost of the next level of `upgrade` for the current level.
func shop_cost(upgrade: Resource) -> int:
	return int(upgrade.costo_para(get_shop_level(str(upgrade.id))))

## Buys one level of `upgrade` when affordable and below max; returns true
## when the purchase happened (crypto-bits deducted and saved).
func buy_upgrade(upgrade: Resource) -> bool:
	var id := str(upgrade.id)
	var lvl := get_shop_level(id)
	if lvl >= int(upgrade.max_niveles):
		return false
	var costo: int = int(upgrade.costo_para(lvl))
	if get_crypto_bits() < costo:
		return false
	data["crypto_bits"] = maxi(0, get_crypto_bits() - costo)
	var arr: Dictionary = data.get("shop_levels", {})
	arr[id] = lvl + 1
	data["shop_levels"] = arr
	save_data()
	return true


# --- Playable characters (Phase 4, T17) -----------------------------------------

## Id of the selected character ("sentinel" when never chosen).
func get_character() -> String:
	return str(data.get("character", "sentinel"))

func set_character(id: String) -> void:
	data["character"] = id
	save_data()

func is_character_unlocked(id: String) -> bool:
	var arr: Array = data.get("characters_unlocked", [])
	return arr.has(id)

func unlock_character(id: String) -> void:
	if is_character_unlocked(id):
		return
	var arr: Array = data.get("characters_unlocked", [])
	arr.append(id)
	data["characters_unlocked"] = arr
	save_data()

## Buys the character with crypto-bits when affordable; true on success.
func buy_character(cost: int) -> bool:
	if get_crypto_bits() < cost:
		return false
	data["crypto_bits"] = maxi(0, get_crypto_bits() - cost)
	save_data()
	return true


# --- Achievements (Phase 4, T18) -------------------------------------------------

## Ids already unlocked.
func get_achievements() -> Array:
	return data.get("achievements", [])

func is_achievement_unlocked(id: String) -> bool:
	return get_achievements().has(id)

## Unlocks `id` when new; returns true when it was just unlocked.
func unlock_achievement(id: String) -> bool:
	if is_achievement_unlocked(id):
		return false
	var arr: Array = data.get("achievements", [])
	arr.append(id)
	data["achievements"] = arr
	save_data()
	return true

## Evaluates the achievements over the run context and unlocks the new ones;
## returns the ids unlocked in this call.
func evaluar_logros(ctx: Dictionary) -> Array:
	var nuevos: Array = []
	for id in Achievements.evaluados(ctx):
		if unlock_achievement(str(id)):
			nuevos.append(str(id))
	return nuevos

## Save migration: guarantees the current schema keys exist (old saves keep
## their values; new keys fall back to defaults). Future versions bump
## "version" and migrate here.
func migrar() -> void:
	if int(data.get("version", 1)) < 1:
		data["version"] = 1
