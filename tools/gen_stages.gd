extends SceneTree
## Genera los 5 .tres de StageData de la campaña (T7, S6).
## Uso: godot --headless --path /Volumes/Externo/survivor -s tools/gen_stages.gd
##
## Las tablas son authored (curva fija guionizada por tramos de minuto, sin
## director adaptativo — consenso del género, ver FASES.md). Reescribir los
## .tres de resources/stages/ con los datos de aquí abajo.

const RUTA_SCRIPT := "res://scripts/systems/stage_data.gd"
const SALIDA := "res://resources/stages/"

const TIPOS_VALIDOS := ["gusano", "troyano", "popup", "spam", "bug", "ransomware"]

func _initialize() -> void:
	var sd_script = load(RUTA_SCRIPT)
	if sd_script == null:
		printerr("no se pudo cargar ", RUTA_SCRIPT)
		quit(1)
		return
	var etapas := _datos_etapas()
	var errores: Array[String] = []
	var da := DirAccess.open("res://")
	if da != null:
		var dir_err := da.make_dir_recursive("resources/stages")
		if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
			printerr("no se pudo crear resources/stages (error %d)" % dir_err)
			quit(1)
			return
	else:
		printerr("no se pudo abrir res:// para crear resources/stages")
		quit(1)
		return
	for dato in etapas:
		var res: Resource = sd_script.new()
		res.set("nombre_clave", dato["nombre_clave"])
		res.set("ruta_tileset", dato["ruta_tileset"])
		res.set("ruta_fondo", dato.get("ruta_fondo", ""))
		res.set("duracion_segundos", float(dato["duracion_segundos"]))
		res.set("mult_vida", float(dato["mult_vida"]))
		res.set("mult_velocidad", float(dato["mult_velocidad"]))
		res.set("mult_dano", float(dato["mult_dano"]))
		res.set("tramos", _copiar_tramos(dato["tramos"]))
		res.set("jefe", (dato.get("jefe", {}) as Dictionary).duplicate(true))
		var problemas: Array = res.call("validar")
		if not problemas.is_empty():
			for p in problemas:
				errores.append("%s: %s" % [dato["nombre_clave"], str(p)])
			errores.append_array(_validar_roster(dato))
		var ruta := SALIDA + str(dato.get("salida", str(dato["nombre_clave"]).trim_prefix("ETAPA_").to_lower())) + ".tres"
		var err := ResourceSaver.save(res, ruta)
		if err != OK:
			errores.append("%s: ResourceSaver error %d" % [ruta, err])
		else:
			print("generado: ", ruta)
	if not errores.is_empty():
		for e in errores:
			printerr("ERROR: ", e)
		quit(1)
		return
	quit(0)

## Validación extra del generador: tipos del roster/miniboss/jefe existentes.
func _validar_roster(dato: Dictionary) -> Array[String]:
	var errores: Array[String] = []
	for t in dato["tramos"]:
		for r in t.get("roster", []):
			if not TIPOS_VALIDOS.has(str(r.get("tipo", ""))):
				errores.append("%s: tipo de roster inválido %s" % [dato["nombre_clave"], str(r.get("tipo", ""))])
		var mb = t.get("miniboss", null)
		if mb != null and not TIPOS_VALIDOS.has(str((mb as Dictionary).get("tipo", ""))):
			errores.append("%s: tipo de miniboss inválido" % dato["nombre_clave"])
	var jefe: Dictionary = dato.get("jefe", {})
	if not jefe.is_empty() and str(jefe.get("escena", "")) != "res://scenes/enemies/kernel_corrupto.tscn":
		errores.append("%s: el jefe debe ser kernel_corrupto" % dato["nombre_clave"])
	return errores

## Copia profunda de los tramos (los Dictionary del dato base no se comparten).
func _copiar_tramos(tramos: Array) -> Array:
	var copia: Array = []
	for t in tramos:
		copia.append((t as Dictionary).duplicate(true))
	return copia

## ---------------------------------------------------------------------------
## Datos authored de las 5 etapas.
## ---------------------------------------------------------------------------

func _r(tipo: String, peso: float, lote: int, elite := false) -> Dictionary:
	return {"tipo": tipo, "peso": peso, "cantidad_lote": lote, "elite": elite}

func _tramo(minuto: int, roster: Array, densidad: float, intervalo: float, \
		eventos: Array = [], miniboss: Dictionary = {}) -> Dictionary:
	var t := {
		"minuto_desde": minuto,
		"roster": roster,
		"densidad_min": densidad,
		"intervalo_spawn": intervalo,
		"eventos": eventos,
	}
	if not miniboss.is_empty():
		t["miniboss"] = miniboss
	return t

func _datos_etapas() -> Array:
	return [
		# 1. Placa Base: introducción (gusanos, luego mixto). Miniboss: Ransomware.
		{
			"nombre_clave": "ETAPA_PLACA_BASE",
			"ruta_tileset": "res://assets/tilesets/placa_base.png",
			"duracion_segundos": 540.0,
			"mult_vida": 1.0, "mult_velocidad": 1.0, "mult_dano": 1.0,
			"tramos": [
				_tramo(0, [_r("gusano", 10.0, 2)], 10.0, 1.3),
				_tramo(2, [_r("gusano", 8.0, 2), _r("popup", 4.0, 1), _r("spam", 5.0, 3)], 16.0, 1.1,
						["pantallazo_azul"]),
				_tramo(4, [_r("gusano", 8.0, 2), _r("spam", 5.0, 3), _r("bug", 3.0, 1)], 22.0, 0.95,
						["lluvia_popups"], {"tipo": "ransomware", "minuto": 4.0, "cantidad": 1}),
				_tramo(6, [_r("gusano", 7.0, 2), _r("troyano", 2.0, 1), _r("popup", 4.0, 2),
						_r("spam", 5.0, 4), _r("bug", 3.0, 2)], 30.0, 0.8,
						["sobrecarga"]),
				_tramo(8, [_r("gusano", 6.0, 2), _r("spam", 6.0, 5), _r("bug", 4.0, 2),
						_r("troyano", 2.0, 1)], 38.0, 0.65,
						["pantallazo_azul", "lluvia_popups"]),
			],
		},
		# 2. Disco Duro: muros de Troyano. Miniboss: enjambre élite de Troyanos.
		{
			"nombre_clave": "ETAPA_DISCO_DURO",
			"ruta_tileset": "res://assets/tilesets/disco_duro.png",
			"duracion_segundos": 540.0,
			"mult_vida": 1.15, "mult_velocidad": 1.05, "mult_dano": 1.1,
			"tramos": [
				_tramo(0, [_r("gusano", 8.0, 2), _r("troyano", 4.0, 1)], 12.0, 1.2),
				_tramo(2, [_r("gusano", 7.0, 2), _r("troyano", 5.0, 2), _r("popup", 3.0, 1)], 18.0, 1.0,
						["lluvia_popups"]),
				_tramo(4, [_r("gusano", 7.0, 2), _r("troyano", 6.0, 2), _r("spam", 4.0, 3)], 24.0, 0.9,
						["sobrecarga"], {"tipo": "troyano", "minuto": 4.0, "cantidad": 3}),
				_tramo(6, [_r("gusano", 6.0, 2), _r("troyano", 7.0, 2), _r("bug", 4.0, 2),
						_r("spam", 4.0, 4)], 32.0, 0.75,
						["pantallazo_azul", "sobrecarga"]),
				_tramo(8, [_r("troyano", 8.0, 3), _r("gusano", 6.0, 3), _r("spam", 5.0, 5),
						_r("bug", 4.0, 2)], 40.0, 0.6,
						["lluvia_popups", "sobrecarga"]),
			],
		},
		# 3. Nube: lluvia de Popup y enjambres de Spam. Miniboss: Popup gigante.
		{
			"nombre_clave": "ETAPA_NUBE",
			"ruta_tileset": "res://assets/tilesets/nube.png",
			"duracion_segundos": 600.0,
			"mult_vida": 1.25, "mult_velocidad": 1.1, "mult_dano": 1.15,
			"tramos": [
				_tramo(0, [_r("popup", 6.0, 2), _r("gusano", 6.0, 2)], 12.0, 1.2),
				_tramo(2, [_r("popup", 7.0, 2), _r("spam", 6.0, 4), _r("gusano", 5.0, 2)], 18.0, 1.0,
						["lluvia_popups"]),
				_tramo(5, [_r("popup", 8.0, 3), _r("spam", 6.0, 4), _r("bug", 3.0, 2)], 26.0, 0.85,
						["lluvia_popups", "pantallazo_azul"],
						{"tipo": "popup", "minuto": 5.0, "cantidad": 4}),
				_tramo(7, [_r("popup", 8.0, 3), _r("spam", 7.0, 5), _r("gusano", 5.0, 3),
						_r("troyano", 3.0, 1)], 34.0, 0.7,
						["sobrecarga", "lluvia_popups"]),
				_tramo(9, [_r("spam", 8.0, 6), _r("popup", 7.0, 4), _r("bug", 5.0, 3)], 42.0, 0.6,
						["lluvia_popups", "sobrecarga"]),
			],
		},
		# 4. Placa Base — sector corrupto: variación difícil del mapa 1.
		# Miniboss: Bug royal (enjambre élite de Bugs).
		{
			"nombre_clave": "ETAPA_PLACA_CORRUPTA",
			"salida": "placa_base_corrupta",
			"ruta_tileset": "res://assets/tilesets/placa_base.png",
			"duracion_segundos": 600.0,
			"mult_vida": 1.35, "mult_velocidad": 1.15, "mult_dano": 1.2,
			"tramos": [
				_tramo(0, [_r("gusano", 7.0, 2), _r("bug", 5.0, 2)], 12.0, 1.15),
				_tramo(2, [_r("gusano", 6.0, 2), _r("bug", 6.0, 2), _r("spam", 5.0, 3)], 18.0, 0.95,
						["pantallazo_azul"]),
				_tramo(5, [_r("bug", 8.0, 3), _r("gusano", 6.0, 2), _r("popup", 4.0, 2)], 26.0, 0.8,
						["sobrecarga"], {"tipo": "bug", "minuto": 5.0, "cantidad": 3}),
				_tramo(7, [_r("bug", 8.0, 3), _r("spam", 6.0, 4), _r("troyano", 4.0, 2),
						_r("gusano", 5.0, 3)], 34.0, 0.7,
						["pantallazo_azul", "lluvia_popups"]),
				_tramo(9, [_r("bug", 9.0, 4), _r("spam", 7.0, 5), _r("popup", 5.0, 3),
						_r("gusano", 5.0, 3)], 42.0, 0.6,
						["sobrecarga", "lluvia_popups"]),
			],
		},
		# 5. Núcleo del Sistema: jefe final Kernel Corrupto al minuto 7.
		{
			"nombre_clave": "ETAPA_NUCLEO",
			"ruta_tileset": "res://assets/tilesets/nucleo.png",
			"duracion_segundos": 600.0,
			"mult_vida": 1.5, "mult_velocidad": 1.2, "mult_dano": 1.3,
			"tramos": [
				_tramo(0, [_r("gusano", 8.0, 2), _r("spam", 4.0, 3)], 14.0, 1.1),
				_tramo(2, [_r("gusano", 7.0, 2), _r("bug", 5.0, 2), _r("popup", 4.0, 2),
						_r("spam", 4.0, 3)], 20.0, 0.95,
						["pantallazo_azul"]),
				_tramo(4, [_r("gusano", 7.0, 2), _r("troyano", 4.0, 2), _r("spam", 5.0, 4),
						_r("bug", 4.0, 2)], 26.0, 0.85,
						["lluvia_popups"]),
				_tramo(6, [_r("gusano", 6.0, 2), _r("troyano", 5.0, 2), _r("popup", 5.0, 2),
						_r("spam", 5.0, 4), _r("bug", 5.0, 3)], 32.0, 0.7,
						["pantallazo_azul", "sobrecarga"]),
				_tramo(7, [_r("gusano", 6.0, 3), _r("spam", 6.0, 5), _r("bug", 5.0, 3)], 36.0, 0.65,
						["lluvia_popups"]),
				_tramo(9, [_r("gusano", 6.0, 3), _r("troyano", 5.0, 2), _r("spam", 6.0, 5),
						_r("bug", 5.0, 3), _r("popup", 4.0, 2)], 44.0, 0.55,
						["sobrecarga", "pantallazo_azul"]),
			],
			"jefe": {"escena": "res://scenes/enemies/kernel_corrupto.tscn", "minuto": 7.0},
		},
	]