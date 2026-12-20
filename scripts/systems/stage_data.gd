class_name StageData
extends Resource
## Data of a campaign stage (T7, S6): name, background/tileset, duration,
## enemy stat multiplier and the authored wave table.
##
## The curve is fixed and scripted (genre consensus: table per minute
## segments, no adaptive director); difficulty between stages rises via the
## stat multiplier + each stage's roster.
##
## Structure of `tramos` (Array of Dictionary, ordered by minute):
##   {
##     "minuto_desde": int,          # stage minute at which it starts
##     "roster": [                   # types that may appear in the segment
##       {"type": String, "peso": float, "cantidad_lote": int, "elite": bool},
##       ...
##     ],
##     "densidad_min": float,        # minimum population the spawner keeps
##     "intervalo_spawn": float,     # seconds between continuous spawn batches
##     "events": [String],          # scripted event keys (T8, S3)
##     "miniboss": {"type": String, "minuto": float, "cantidad": int},  # optional
##   }
##
## `boss` (optional): {"escena": String, "minuto": float} — only the core.
## The .tres are generated/updated with `godot --headless --path . -s tools/gen_stages.gd`.

## Valid event keys (T8, S3): the spawner only schedules these; each
## one is a script in scripts/events/ with the common EventBase API.
const EVENTOS_VALIDOS: Array[String] = ["pantallazo_azul", "lluvia_popups", "sobrecarga"]

## tr() key of the stage name (es/en).
@export var name_clave := ""
## Ground tileset (assets/tilesets/*.png, 32x32).
@export var path_tileset := ""
## Optional parallax background (texture); empty = fixed palette color.
@export var background_path := ""
## Stage duration in seconds (480-600: ~8-10 min per stage).
@export_range(480, 600) var duracion_segundos := 480
## Stage enemy stat multipliers (health/speed/damage).
@export var mult_health := 1.0
@export var mult_speed := 1.0
@export var mult_dano := 1.0
## Wave table (see structure above).
@export var tramos: Array = []
## Jefe final programado (optional): {"escena": path, "minuto": minuto}.
@export var boss: Dictionary = {}

## Active segment at a given minute (the one with the greatest `minuto_desde` not exceeding it).
func tramo_en(minuto: int) -> Dictionary:
	var elegido: Dictionary = {}
	for t in tramos:
		if t is Dictionary and int(t.get("minuto_desde", 0)) <= minuto:
			elegido = t
	return elegido

## true if the stage ends with a boss (victory on defeating it).
func has_boss() -> bool:
	return not boss.is_empty()

## Table validation problems (empty = valid). Used by
## tools/check_project.gd and the stage generator.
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