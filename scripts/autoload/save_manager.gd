extends Node
## Guardado en user://save.json con FileAccess: volúmenes, ajustes y progreso
## de campaña (T7): cripto-bits, etapas desbloqueadas y mejor resultado por
## etapa. La tienda (Panel de Control) es fase 4.

signal loaded
signal saved

const RUTA := "user://save.json"
## Cantidad de etapas de la campaña (ver scripts/systems/etapas.gd).
const ETAPAS := 5

## Valores por defecto; load_data() los fusiona con lo guardado.
var data := {
	"volumes": {"Master": 1.0, "Música": 0.8, "SFX": 0.8, "UI": 0.8},
	"settings": {"locale": "es", "vibration": true, "efectos_visual": true},
	"cripto_bits": 0,
	"etapa_desbloqueada": [true, false, false, false, false],
	"mejor_resultado": [[], [], [], [], []],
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

## Fusión recursiva: sólo acepta claves ya conocidas y del mismo tipo.
func _fusionar(destino: Dictionary, origen: Dictionary) -> void:
	for k in origen:
		if not destino.has(k):
			continue
		if destino[k] is Dictionary and origen[k] is Dictionary:
			_fusionar(destino[k], origen[k])
		elif typeof(destino[k]) == typeof(origen[k]) or (destino[k] is float and origen[k] is int):
			destino[k] = origen[k]

# --- Progreso de campaña (T7, S8) ---------------------------------------------

## Cripto-bits acumulados entre partidas (la tienda es fase 4).
func get_cripto_bits() -> int:
	return int(data.get("cripto_bits", 0))

func sumar_cripto_bits(cantidad: int) -> void:
	data["cripto_bits"] = maxi(0, get_cripto_bits() + cantidad)
	save_data()

## true si la etapa `indice` está desbloqueada (desbloqueo progresivo).
func etapa_desbloqueada(indice: int) -> bool:
	var arr: Array = data.get("etapa_desbloqueada", [])
	if indice < 0 or indice >= arr.size():
		return false
	return bool(arr[indice])

func desbloquear_etapa(indice: int) -> void:
	var arr: Array = data.get("etapa_desbloqueada", [])
	if indice < 0 or indice >= arr.size() or bool(arr[indice]):
		return
	arr[indice] = true
	save_data()

## Mejor resultado de la etapa `indice`: [bajas, tiempo_seg, nivel, victoria,
## cripto] o Array vacío si nunca se ha jugado.
func obtener_mejor_resultado(indice: int) -> Array:
	var arr: Array = data.get("mejor_resultado", [])
	if indice < 0 or indice >= arr.size():
		return []
	var entrada: Array = arr[indice]
	return entrada if not entrada.is_empty() else []

## Guarda el resultado si es mejor que el anterior: primero victoria, después
## más bajas (empate: el más rápido).
func registrar_resultado(indice: int, resultado: Dictionary) -> void:
	var arr: Array = data.get("mejor_resultado", [])
	if indice < 0 or indice >= arr.size():
		return
	var nueva := [
		int(resultado.get("bajas", 0)),
		float(resultado.get("tiempo_seg", 0.0)),
		int(resultado.get("nivel", 1)),
		bool(resultado.get("victoria", false)),
		int(resultado.get("cripto", 0)),
	]
	var anterior: Array = arr[indice]
	if anterior.is_empty() or _es_mejor(nueva, anterior):
		arr[indice] = nueva
		save_data()

func _es_mejor(nuevo: Array, viejo: Array) -> bool:
	if bool(nuevo[3]) != bool(viejo[3]):
		return bool(nuevo[3])
	if int(nuevo[0]) != int(viejo[0]):
		return int(nuevo[0]) > int(viejo[0])
	return float(nuevo[1]) < float(viejo[1])
