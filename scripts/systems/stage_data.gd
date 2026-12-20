class_name StageData
extends Resource
## Datos de una stage de la campaña (T7, S6): nombre, fondo/tileset, duración,
## multiplicador de stats de enemy y la tabla de oleadas authored.
##
## La curva es fija y guionizada (consenso del género: tabla por tramos de
## minuto, sin director adaptativo); la dificultad entre stages sube por el
## multiplicador de stats + el roster de cada stage.
##
## Estructura de `tramos` (Array de Dictionary, ordenados por minuto):
##   {
##     "minuto_desde": int,          # minuto de la stage en el que empieza
##     "roster": [                   # tipos que pueden aparecer en el tramo
##       {"tipo": String, "peso": float, "cantidad_lote": int, "elite": bool},
##       ...
##     ],
##     "densidad_min": float,        # población mínima que el spawner mantiene
##     "intervalo_spawn": float,     # segundos entre lotes de spawn continuo
##     "eventos": [String],          # claves de eventos guionizados (T8, S3)
##     "miniboss": {"tipo": String, "minuto": float, "cantidad": int},  # opcional
##   }
##
## `boss` (opcional): {"escena": String, "minuto": float} — sólo el núcleo.
## Los .tres se generan/actualizan con `godot --headless --path . -s tools/gen_stages.gd`.

## Claves de evento válidas (T8, S3): el spawner sólo programa estas; cada
## una es un script en scripts/events/ con la API común de EventoBase.
const EVENTOS_VALIDOS: Array[String] = ["pantallazo_azul", "lluvia_popups", "sobrecarga"]

## Clave tr() del nombre de la stage (es/en).
@export var nombre_clave := ""
## Tileset del suelo (assets/tilesets/*.png, 32x32).
@export var ruta_tileset := ""
## Fondo parallax opcional (textura); vacío = color de la paleta fija.
@export var ruta_fondo := ""
## Duración de la stage en segundos (480-600: ~8-10 min por stage).
@export_range(480, 600) var duracion_segundos := 480
## Multiplicadores de stats de enemy de la stage (health/speed/daño).
@export var mult_vida := 1.0
@export var mult_velocidad := 1.0
@export var mult_dano := 1.0
## Tabla de oleadas (ver estructura arriba).
@export var tramos: Array = []
## Jefe final programado (opcional): {"escena": ruta, "minuto": minuto}.
@export var boss: Dictionary = {}

## Tramo activo en un minuto dado (el de `minuto_desde` mayor que no lo supere).
func tramo_en(minuto: int) -> Dictionary:
	var elegido: Dictionary = {}
	for t in tramos:
		if t is Dictionary and int(t.get("minuto_desde", 0)) <= minuto:
			elegido = t
	return elegido

## true si la stage termina con boss (victoria al derrotarlo).
func tiene_jefe() -> bool:
	return not boss.is_empty()

## Problemas de validación de la tabla (vacío = válida). Lo usa
## tools/check_project.gd y el generador de stages.
func validate() -> Array[String]:
	var problemas: Array[String] = []
	if nombre_clave == "":
		problemas.append("nombre_clave vacío")
	if ruta_tileset == "" or not FileAccess.file_exists(ruta_tileset):
		problemas.append("ruta_tileset inexistente: " + ruta_tileset)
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
			if str(r.get("tipo", "")) == "":
				problemas.append("roster sin tipo en el tramo %d" % m)
			if float(r.get("peso", 0.0)) <= 0.0:
				problemas.append("peso <= 0 en el tramo %d" % m)
			if int(r.get("cantidad_lote", 0)) < 1:
				problemas.append("cantidad_lote < 1 en el tramo %d" % m)
		if float(t.get("densidad_min", 0.0)) <= 0.0:
			problemas.append("densidad_min <= 0 en el tramo %d" % m)
		if float(t.get("intervalo_spawn", 0.0)) <= 0.0:
			problemas.append("intervalo_spawn <= 0 en el tramo %d" % m)
		if not (t.get("eventos", null) is Array):
			problemas.append("eventos no es Array en el tramo %d" % m)
		else:
			for clave in t.get("eventos", []):
				if not EVENTOS_VALIDOS.has(str(clave)):
					problemas.append("evento desconocido '%s' en el tramo %d" % [str(clave), m])
	var ultimo := int(tramos[tramos.size() - 1].get("minuto_desde", 0))
	if int(tramos[0].get("minuto_desde", -1)) != 0:
		problemas.append("el primer tramo no empieza en el minuto 0")
	if float(ultimo) * 60.0 >= duracion_segundos:
		problemas.append("los tramos no cubren la duración (%.0f s)" % duracion_segundos)
	if not boss.is_empty():
		if str(boss.get("escena", "")) == "":
			problemas.append("boss sin escena")
		if float(boss.get("minuto", 0.0)) <= 0.0 or float(boss.get("minuto", 0.0)) * 60.0 >= duracion_segundos:
			problemas.append("minuto del boss fuera de la duración")
	return problemas