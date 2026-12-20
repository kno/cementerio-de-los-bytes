class_name PassiveData
extends Resource
## Pasivo equipado: efecto acumulativo sobre las estadísticas del player y
## de las weapons (lo agrega el Arsenal, scripts/weapons/arsenal.gd).
## Un passive puede tener un efecto secundario opcional (p. ej. CPU Overclock:
## cadencia + speed de projectile).

enum Efecto {
	NINGUNO,
	HEALTH_MAX,        # suma plana a la health máxima
	CADENCIA,        # multiplicador de cadencia de todas las weapons
	VEL_PROYECTIL,   # multiplicador de speed de projectile
	RADIO_IMAN,      # multiplicador del radio de recogida de gemas
	PROYECTILES,     # projectiles extra (parcial: se redondea hacia abajo)
	PENETRACION,     # penetración extra (parcial: se redondea hacia abajo)
	DANO,            # multiplicador de daño de todas las weapons
}

## Identificador único (lo usan las evoluciones para request este passive).
@export var id := ""
## Clave de traducción del nombre mostrado (tr()).
@export var nombre_clave := ""
## Ruta del icono 16x16 mostrado en HUD y panel de level.
@export var icono := ""
## Nivel máximo del passive.
@export_range(1, 10) var max_level := 5
## Efecto principal y su valor por level.
@export var efecto := Efecto.NINGUNO
@export var valor := 0.0
## Efecto secundario opcional y su valor por level.
@export var efecto_secundario := Efecto.NINGUNO
@export var valor_secundario := 0.0
## Clave de traducción (tr()) de la línea que da contexto al passive
## (opcional; el efecto numérico se genera de efecto/valor reales).
@export var descripcion_clave := ""

# --- Descripción para el panel de level (T5, S1/S4) -----------------------------

## Descripción de la opción del panel: contexto (descripcion_clave, si se
## define) + efecto con los números reales del recurso (valor por level
## acumulado; nada hardcodeado en la UI). Con next_level > level (mejora
## equipada) muestra el salto actual → siguiente cuando es representable.
func descripcion(level: int = 1, next_level: int = 0) -> String:
	var lineas: Array[String] = []
	if descripcion_clave != "":
		lineas.append(tr(descripcion_clave))
	_linea_efecto(lineas, efecto, valor, level, next_level)
	_linea_efecto(lineas, efecto_secundario, valor_secundario, level, next_level)
	return "\n".join(lineas)

func _linea_efecto(lineas: Array[String], efecto: int, valor: float, \
		level: int, next_level: int) -> void:
	if efecto == Efecto.NINGUNO or valor == 0.0:
		return
	var clave := "EF_" + str(Efecto.keys()[efecto])
	match efecto:
		Efecto.PROYECTILES, Efecto.PENETRACION:
			# Se aplican redondeando hacia abajo: se muestra el valor por
			# level del recurso (el acumulado depende también del level).
			lineas.append(tr(clave) % ["+" + _fmt_num(valor)])
			return
	var actual := ""
	var siguiente := ""
	if efecto == Efecto.HEALTH_MAX:
		actual = "+%d" % int(round(valor * level))
		if next_level > level:
			siguiente = "+%d" % int(round(valor * next_level))
	else:
		# Multiplicadores: se muestran como porcentaje acumulado.
		actual = "+%d%%" % int(round(valor * level * 100.0))
		if next_level > level:
			siguiente = "+%d%%" % int(round(valor * next_level * 100.0))
	if siguiente != "":
		lineas.append(tr(clave) % [actual + " → " + siguiente])
	else:
		lineas.append(tr(clave) % [actual])

## Entero si lo es; si no, un decimal (evita "0.50" cuando se quiere "0.5").
static func _fmt_num(v: float) -> String:
	if is_equal_approx(v, round(v)):
		return str(int(round(v)))
	return str(snappedf(v, 0.1))