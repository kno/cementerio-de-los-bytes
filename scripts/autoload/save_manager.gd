extends Node
## Guardado en user://save.json con FileAccess: volúmenes, ajustes y progreso
## de campaña (T7): crypto-bits, stages desbloqueadas y mejor result por
## stage. La tienda (Panel de Control) es fase 4.

signal loaded
signal saved

const RUTA := "user://save.json"
## Cantidad de stages de la campaña (ver scripts/systems/stages.gd).
const ETAPAS := 5

## Valores por defecto; load_data() los fusiona con lo guardado.
var data := {
	"volumes": {"Master": 1.0, "Música": 0.8, "SFX": 0.8, "UI": 0.8},
	"settings": {"locale": "es", "vibration": true, "efectos_visual": true},
	"crypto_bits": 0,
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
	# Idioma: ES por defecto salvo preferencia guardada.
	TranslationServer.set_locale(str(data["settings"]["locale"]))
	loaded.emit()

func save_data() -> void:
	var f := FileAccess.open(RUTA, FileAccess.WRITE)
	if f == null:
		push_warning("SaveManager: no se pudo escribir %s (error %d)" % [RUTA, FileAccess.get_open_error()])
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

## Fusión recursiva: sólo acepta claves ya conocidas y del mismo type.
func _fusionar(destino: Dictionary, origin: Dictionary) -> void:
	for k in origin:
		if not destino.has(k):
			continue
		if destino[k] is Dictionary and origin[k] is Dictionary:
			_fusionar(destino[k], origin[k])
		elif typeof(destino[k]) == typeof(origin[k]) or (destino[k] is float and origin[k] is int):
			destino[k] = origin[k]

# --- Progreso de campaña (T7, S8) ---------------------------------------------

## Cripto-bits acumulados entre runs (la tienda es fase 4).
func get_crypto_bits() -> int:
	return int(data.get("crypto_bits", 0))

func add_crypto_bits(cantidad: int) -> void:
	data["crypto_bits"] = maxi(0, get_crypto_bits() + cantidad)
	save_data()

## true si la stage `index` está desbloqueada (desbloqueo progresivo).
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

## Mejor result de la stage `index`: [kills, time_seg, level, victoria,
## crypto] o Array vacío si nunca se ha jugado.
func get_best_result(index: int) -> Array:
	var arr: Array = data.get("best_result", [])
	if index < 0 or index >= arr.size():
		return []
	var entrada: Array = arr[index]
	return entrada if not entrada.is_empty() else []

## Guarda el result si es mejor que el anterior: primero victoria, después
## más kills (empate: el más rápido).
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
