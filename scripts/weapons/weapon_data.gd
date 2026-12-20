class_name WeaponData
extends Resource
## Datos de un weapon. Ping.exe vive en resources/weapons/ping_exe.tres.
## Fase 2: cada weapon base lleva sus 5 levels de datos en `levels`
## (WeaponStats); las evoluciones llevan 1 level. Los campos planos legacy
## (dano, cadencia, ...) se mantienen como los stats del level 1 para
## compatibilidad con ping_exe.tres de la Fase 1.

enum Modo {
	PROYECTIL,  # vuelo recto hacia el enemy más cercano (Ping.exe, Sudo_Strike)
	ANILLO,     # daño de aura alrededor del player (Firewall.dll)
	ONDA,       # wave expansiva que daña y aturde (Pulso EMP)
	RAYO,       # rayo/beam al enemy más cercano (Scan_Beam)
	DRON,       # dron orbital que dispara (Antivirus_Drone)
}

@export var nombre := "Ping.exe"
## Modo de disparo (ver enum arriba).
@export var modo: Modo = Modo.PROYECTIL
## Niveles de WeaponStats (5 en weapons base; 1 en evoluciones).
@export var levels: Array[WeaponStats] = []
## Ruta del icono 16x16 (HUD y panel de level).
@export var icono := ""
## Ruta de la textura del projectile (vacía = la de Ping.exe).
@export var textura_proyectil := ""
## Nombre del sfx de disparo (assets/audio/sfx/<nombre>_<n>.ogg).
@export var sfx := "disparo_ping"
## Ruta de la evolución (weapon+passive a level máximo la ofrecen); "" si no hay.
@export var evoluciona_a := ""
## Id del passive requerido (PassiveData.id) para que la evolución salga.
@export var passive_requerido := ""
## (Evoluciones) ruta del weapon base que reemplaza.
@export var base := ""
## Clave de traducción (tr()) de la línea que explica qué hace el weapon.
## El panel de level la muestra junto a los stats reales del recurso.
@export var descripcion_clave := ""

# --- Campos legacy (Fase 1): stats del level 1 de Ping.exe -------------------

## Daño base por impacto.
@export_range(0.1, 200.0) var dano := 10.0
## Disparos por segundo.
@export_range(0.1, 20.0) var cadencia := 2.0
## Proyectiles por disparo.
@export_range(1, 8) var projectiles := 1
## Enemigos adicionales que atraviesa el projectile.
@export_range(0, 8) var penetracion := 0
## Velocidad del projectile en px/s.
@export_range(10.0, 1000.0) var speed := 190.0
@export_range(0.0, 1.0) var prob_critico := 0.15
@export_range(1.0, 5.0) var mult_critico := 2.0
## Radio de auto-apuntado al enemy más cercano.
@export_range(20.0, 800.0) var rango := 160.0
## Color de la estela/brillo del projectile.
@export var color_estela := Color("00E5FF")

const ROMANOS := ["", " Mk II", " Mk III", " Mk IV", " Mk V"]

## Nombre visible del weapon en un level dado (escalado con "Mk II..V").
func nombre_para_nivel(level: int) -> String:
	return nombre + ROMANOS[clampi(level - 1, 0, ROMANOS.size() - 1)]

## Cuántos levels de dato tiene el weapon.
func max_level() -> int:
	return maxi(1, levels.size())

## Stats del weapon en un level dado (1..levels.size()). Si el recurso no trae
## levels (compatibilidad Fase 1), sintetiza uno con los campos planos.
func stats_de(level: int) -> WeaponStats:
	if levels.is_empty():
		var st := WeaponStats.new()
		st.dano = dano
		st.cadencia = cadencia
		st.projectiles = projectiles
		st.penetracion = penetracion
		st.speed = speed
		st.prob_critico = prob_critico
		st.mult_critico = mult_critico
		st.rango = rango
		st.color = color_estela
		return st
	return levels[clampi(level - 1, 0, levels.size() - 1)]

# --- Descripción para el panel de level (T5, S1/S4) -----------------------------

## Descripción de la opción del panel: línea de contexto (descripcion_clave) +
## stats con los números reales del recurso (nada hardcodeado en la UI). Con
## next_level > level (mejora de weapon equipada), cada stat que cambia
## muestra el salto actual → siguiente; si ninguno cambia, los valores actuales.
func descripcion(level: int = 1, next_level: int = 0) -> String:
	var lineas: Array[String] = []
	if descripcion_clave != "":
		lineas.append(tr(descripcion_clave))
	var st_actual := stats_de(level)
	var st_siguiente: WeaponStats = null
	if next_level > level and next_level <= max_level():
		st_siguiente = stats_de(next_level)
	var hay_cambio := false
	if st_siguiente != null:
		for c in _campos_stats():
			if _stat(st_actual, c) != _stat(st_siguiente, c):
				hay_cambio = true
	for c in _campos_stats():
		var v_act := _stat(st_actual, c)
		if st_siguiente == null:
			# Opción nueva/evolución: valor actual del recurso.
			if _es_opcional(c) and v_act == 0.0:
				continue
			lineas.append(_linea_stat(c, v_act, -1.0))
		else:
			# Mejora: solo stats que cambian (o todos, si ninguno cambia).
			var v_sig := _stat(st_siguiente, c)
			if v_sig != v_act:
				lineas.append(_linea_stat(c, v_act, v_sig))
			elif not hay_cambio and not (_es_opcional(c) and v_act == 0.0):
				lineas.append(_linea_stat(c, v_act, -1.0))
	return "\n".join(lineas)

## Stats relevantes según el modo de disparo (los que explican el weapon).
func _campos_stats() -> Array[String]:
	match modo:
		Modo.ANILLO:
			return ["dano", "cadencia", "radio"]
		Modo.ONDA:
			return ["dano", "radio", "aturdir"]
		Modo.RAYO:
			return ["dano", "cadencia", "penetracion"]
		_:
			# PROYECTIL y DRON (la penetración del dron es 0 en todos sus levels).
			return ["dano", "cadencia", "projectiles"]

## Stats que solo se muestran cuando aplican (valor > 0).
func _es_opcional(campo: String) -> bool:
	return campo in ["radio", "aturdir", "penetracion"]

func _stat(st: WeaponStats, campo: String) -> float:
	return float(st.get(campo))

func _linea_stat(campo: String, actual: float, siguiente: float) -> String:
	var texto := tr("STAT_" + campo.to_upper())
	if siguiente >= 0.0:
		return texto % [_fmt_num(actual) + " → " + _fmt_num(siguiente)]
	return texto % [_fmt_num(actual)]

## Entero si lo es; si no, un decimal (evita "2.0" cuando se quiere "2").
static func _fmt_num(v: float) -> String:
	if is_equal_approx(v, round(v)):
		return str(int(round(v)))
	return str(snappedf(v, 0.1))