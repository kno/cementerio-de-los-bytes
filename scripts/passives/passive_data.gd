class_name PassiveData
extends Resource
## Pasivo equipado: efecto acumulativo sobre las estadísticas del jugador y
## de las armas (lo agrega el Arsenal, scripts/weapons/arsenal.gd).
## Un pasivo puede tener un efecto secundario opcional (p. ej. CPU Overclock:
## cadencia + velocidad de proyectil).

enum Efecto {
	NINGUNO,
	VIDA_MAX,        # suma plana a la vida máxima
	CADENCIA,        # multiplicador de cadencia de todas las armas
	VEL_PROYECTIL,   # multiplicador de velocidad de proyectil
	RADIO_IMAN,      # multiplicador del radio de recogida de gemas
	PROYECTILES,     # proyectiles extra (parcial: se redondea hacia abajo)
	PENETRACION,     # penetración extra (parcial: se redondea hacia abajo)
	DANO,            # multiplicador de daño de todas las armas
}

## Identificador único (lo usan las evoluciones para pedir este pasivo).
@export var id := ""
## Clave de traducción del nombre mostrado (tr()).
@export var nombre_clave := ""
## Ruta del icono 16x16 mostrado en HUD y panel de nivel.
@export var icono := ""
## Nivel máximo del pasivo.
@export_range(1, 10) var nivel_max := 5
## Efecto principal y su valor por nivel.
@export var efecto := Efecto.NINGUNO
@export var valor := 0.0
## Efecto secundario opcional y su valor por nivel.
@export var efecto_secundario := Efecto.NINGUNO
@export var valor_secundario := 0.0
## Clave de traducción (tr()) de la línea que da contexto al pasivo
## (opcional; el efecto numérico se genera de efecto/valor reales).
@export var descripcion_clave := ""

# --- Descripción para el panel de nivel (T5, S1/S4) -----------------------------

## Descripción de la opción del panel: contexto (descripcion_clave, si se
## define) + efecto con los números reales del recurso (valor por nivel
## acumulado; nada hardcodeado en la UI). Con nivel_siguiente > nivel (mejora
## equipada) muestra el salto actual → siguiente cuando es representable.
func descripcion(nivel: int = 1, nivel_siguiente: int = 0) -> String:
	var lineas: Array[String] = []
	if descripcion_clave != "":
		lineas.append(tr(descripcion_clave))
	_linea_efecto(lineas, efecto, valor, nivel, nivel_siguiente)
	_linea_efecto(lineas, efecto_secundario, valor_secundario, nivel, nivel_siguiente)
	return "\n".join(lineas)

func _linea_efecto(lineas: Array[String], efecto: int, valor: float, \
		nivel: int, nivel_siguiente: int) -> void:
	if efecto == Efecto.NINGUNO or valor == 0.0:
		return
	var clave := "EF_" + str(Efecto.keys()[efecto])
	match efecto:
		Efecto.PROYECTILES, Efecto.PENETRACION:
			# Se aplican redondeando hacia abajo: se muestra el valor por
			# nivel del recurso (el acumulado depende también del nivel).
			lineas.append(tr(clave) % ["+" + _fmt_num(valor)])
			return
	var actual := ""
	var siguiente := ""
	if efecto == Efecto.VIDA_MAX:
		actual = "+%d" % int(round(valor * nivel))
		if nivel_siguiente > nivel:
			siguiente = "+%d" % int(round(valor * nivel_siguiente))
	else:
		# Multiplicadores: se muestran como porcentaje acumulado.
		actual = "+%d%%" % int(round(valor * nivel * 100.0))
		if nivel_siguiente > nivel:
			siguiente = "+%d%%" % int(round(valor * nivel_siguiente * 100.0))
	if siguiente != "":
		lineas.append(tr(clave) % [actual + " → " + siguiente])
	else:
		lineas.append(tr(clave) % [actual])

## Entero si lo es; si no, un decimal (evita "0.50" cuando se quiere "0.5").
static func _fmt_num(v: float) -> String:
	if is_equal_approx(v, round(v)):
		return str(int(round(v)))
	return str(snappedf(v, 0.1))