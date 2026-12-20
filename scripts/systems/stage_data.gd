class_name StageData
extends Resource
## Datos de una stage de la campaña (T7, S6): name, background/tileset, duración,
## multiplicador de stats de enemy y la tabla de oleadas authored.
##
## La curva es fija y guionizada (consenso del género: tabla por tramos de
## minuto, sin director adaptativo); la dificultad entre stages sube por el
## multiplicador de stats + el roster de cada stage.
##
## Estructura de `tramos` (Array de Dictionary, ordenados por minuto):
##   {
##     "minuto_desde": int,          # minuto de la stage en el que starts
##     "roster": [                   # types que pueden aparecer en el tramo
##       {"type": String, "peso": float, "cantidad_lote": int, "elite": bool},
##       ...
##     ],
##     "densidad_min": float,        # población mínima que el spawner manhas
##     "intervalo_spawn": float,     # segundos entre lotes de spawn continuo
##     "events": [String],          # claves de events guionizados (T8, S3)
##     "miniboss": {"type": String, "minuto": float, "cantidad": int},  # optional
##   }
##
## `boss` (optional): {"escena": String, "minuto": float} — sólo el núcleo.
## Los .tres se generan/actualizan con `godot --headless --path . -s tools/gen_stages.gd`.

## Claves de event válidas (T8, S3): el spawner sólo programa estas; cada
## una es un script en scripts/events/ con la API común de EventoBase.
const EVENTOS_VALIDOS: Array[String] = ["pantallazo_azul", "lluvia_popups", "sobrecarga"]

## Clave tr() del name de la stage (es/en).
@export var name_clave := ""
## Tileset del suelo (assets/tilesets/*.png, 32x32).
@export var path_tileset := ""
## Fondo parallax optional (texture); vacío = color de la paleta fija.
@export var background_path := ""
## Duración de la stage en segundos (480-600: ~8-10 min por stage).
@export_range(480, 600) var duracion_segundos := 480
## Multiplicadores de stats de enemy de la stage (health/speed/daño).
@export var mult_health := 1.0
@export var mult_speed := 1.0
@export var mult_dano := 1.0
## Tabla de oleadas (ver estructura arriba).
@export var tramos: Array = []
## Jefe final programado (optional): {"escena": path, "minuto": minuto}.
@export var boss: Dictionary = {}

## Tramo active en un minuto dado (el de `minuto_desde` mayor que no lo supere).
func tramo_en(minuto: int) -> Dictionary:
	var elegido: Dictionary = {}
	for t in tramos:
		if t is Dictionary and int(t.get("minuto_desde", 0)) <= minuto:
			elegido = t
	return elegido

## true si la stage termina con boss (victoria al derrotarlo).
func has_boss() -> bool:
	return not boss.is_empty()

## Problemas de validación de la tabla (vacío = válida). Lo usa
## tools/check_project.gd y el generador de stages.
func validate() -> Array[String]:
	var problemas: Array[String] = []
	if name_clave == "":
		problemas.append("name_clave vacío")
	if path_tileset == "" or not FileAccess.file_exists(path_tileset):
		problemas.append("path_tileset inexistente: " + path_tileset)
	if duracion_segundos < 480.0 or duracion_segundos > 600.0:
		problemas.append("duracion_segundos fuera de 480-600: %f" % duracion_segundos)
	if tramos.is_empty():
		problemas.append("sin tramos")
		return problemas
	var prev := -1
	for t in tramos:
		if not (t is Dictionary):
			problemas.append("tramo no es Dictionary")
			continue
		var m := int(t.get("minuto_desde", -1))
		if m <= prev:
			problemas.append("minuto_desde no creciente en el tramo %d" % m)
		prev = m
		var roster: Array = t.get("roster", [])
		if roster.is_empty():
			problemas.append("tramo %d sin roster" % m)
		for r in roster:
			if not (r is Dictionary):
				problemas.append("entrada de roster no es Dictionary")
				continue
			if str(r.get("type", "")) == "":
				problemas.append("roster sin type en el tramo %d" % m)
			if float(r.get("peso", 0.0)) <= 0.0:
				problemas.append("peso <= 0 en el tramo %d" % m)
			if int(r.get("cantidad_lote", 0)) < 1:
				problemas.append("cantidad_lote < 1 en el tramo %d" % m)
		if float(t.get("densidad_min", 0.0)) <= 0.0:
			problemas.append("densidad_min <= 0 en el tramo %d" % m)
		if float(t.get("intervalo_spawn", 0.0)) <= 0.0:
			problemas.append("intervalo_spawn <= 0 en el tramo %d" % m)
		if not (t.get("events", null) is Array):
			problemas.append("events no es Array en el tramo %d" % m)
		else:
			for clave in t.get("events", []):
				if not EVENTOS_VALIDOS.has(str(clave)):
					problemas.append("event desconocido '%s' en el tramo %d" % [str(clave), m])
	var ultimo := int(tramos[tramos.size() - 1].get("minuto_desde", 0))
	if int(tramos[0].get("minuto_desde", -1)) != 0:
		problemas.append("el primer tramo no starts en el minuto 0")
	if float(ultimo) * 60.0 >= duracion_segundos:
		problemas.append("los tramos no cubren la duración (%.0f s)" % duracion_segundos)
	if not boss.is_empty():
		if str(boss.get("escena", "")) == "":
			problemas.append("boss sin escena")
		if float(boss.get("minuto", 0.0)) <= 0.0 or float(boss.get("minuto", 0.0)) * 60.0 >= duracion_segundos:
			problemas.append("minuto del boss fuera de la duración")
	return problemas