class_name WeaponData
extends Resource
## Datos de un arma. Ping.exe vive en resources/weapons/ping_exe.tres.
## Fase 2: cada arma base lleva sus 5 niveles de datos en `niveles`
## (WeaponStats); las evoluciones llevan 1 nivel. Los campos planos legacy
## (dano, cadencia, ...) se mantienen como los stats del nivel 1 para
## compatibilidad con ping_exe.tres de la Fase 1.

enum Modo {
	PROYECTIL,  # vuelo recto hacia el enemigo más cercano (Ping.exe, Sudo_Strike)
	ANILLO,     # daño de aura alrededor del jugador (Firewall.dll)
	ONDA,       # onda expansiva que daña y aturde (Pulso EMP)
	RAYO,       # rayo/beam al enemigo más cercano (Scan_Beam)
	DRON,       # dron orbital que dispara (Antivirus_Drone)
}

@export var nombre := "Ping.exe"
## Modo de disparo (ver enum arriba).
@export var modo: Modo = Modo.PROYECTIL
## Niveles de WeaponStats (5 en armas base; 1 en evoluciones).
@export var niveles: Array[WeaponStats] = []
## Ruta del icono 16x16 (HUD y panel de nivel).
@export var icono := ""
## Ruta de la textura del proyectil (vacía = la de Ping.exe).
@export var textura_proyectil := ""
## Nombre del sfx de disparo (assets/audio/sfx/<nombre>_<n>.ogg).
@export var sfx := "disparo_ping"
## Ruta de la evolución (arma+pasivo a nivel máximo la ofrecen); "" si no hay.
@export var evoluciona_a := ""
## Id del pasivo requerido (PassiveData.id) para que la evolución salga.
@export var pasivo_requerido := ""
## (Evoluciones) ruta del arma base que reemplaza.
@export var base := ""
## Clave de traducción (tr()) de la línea que explica qué hace el arma.
## El panel de nivel la muestra junto a los stats reales del recurso.
@export var descripcion_clave := ""

# --- Campos legacy (Fase 1): stats del nivel 1 de Ping.exe -------------------

## Daño base por impacto.
@export_range(0.1, 200.0) var dano := 10.0
## Disparos por segundo.
@export_range(0.1, 20.0) var cadencia := 2.0
## Proyectiles por disparo.
@export_range(1, 8) var proyectiles := 1
## Enemigos adicionales que atraviesa el proyectil.
@export_range(0, 8) var penetracion := 0
## Velocidad del proyectil en px/s.
@export_range(10.0, 1000.0) var velocidad := 190.0
@export_range(0.0, 1.0) var prob_critico := 0.15
@export_range(1.0, 5.0) var mult_critico := 2.0
## Radio de auto-apuntado al enemigo más cercano.
@export_range(20.0, 800.0) var rango := 160.0
## Color de la estela/brillo del proyectil.
@export var color_estela := Color("00E5FF")

const ROMANOS := ["", " Mk II", " Mk III", " Mk IV", " Mk V"]

## Nombre visible del arma en un nivel dado (escalado con "Mk II..V").
func nombre_para_nivel(nivel: int) -> String:
	return nombre + ROMANOS[clampi(nivel - 1, 0, ROMANOS.size() - 1)]

## Cuántos niveles de dato tiene el arma.
func nivel_max() -> int:
	return maxi(1, niveles.size())

## Stats del arma en un nivel dado (1..niveles.size()). Si el recurso no trae
## niveles (compatibilidad Fase 1), sintetiza uno con los campos planos.
func stats_de(nivel: int) -> WeaponStats:
	if niveles.is_empty():
		var st := WeaponStats.new()
		st.dano = dano
		st.cadencia = cadencia
		st.proyectiles = proyectiles
		st.penetracion = penetracion
		st.velocidad = velocidad
		st.prob_critico = prob_critico
		st.mult_critico = mult_critico
		st.rango = rango
		st.color = color_estela
		return st
	return niveles[clampi(nivel - 1, 0, niveles.size() - 1)]

# --- Descripción para el panel de nivel (T5, S1/S4) -----------------------------

## Descripción de la opción del panel: línea de contexto (descripcion_clave) +
## stats con los números reales del recurso (nada hardcodeado en la UI). Con
## nivel_siguiente > nivel (mejora de arma equipada), cada stat que cambia
## muestra el salto actual → siguiente; si ninguno cambia, los valores actuales.
func descripcion(nivel: int = 1, nivel_siguiente: int = 0) -> String:
	var lineas: Array[String] = []
	if descripcion_clave != "":
		lineas.append(tr(descripcion_clave))
	var st_actual := stats_de(nivel)
	var st_siguiente: WeaponStats = null
	if nivel_siguiente > nivel and nivel_siguiente <= nivel_max():
		st_siguiente = stats_de(nivel_siguiente)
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

## Stats relevantes según el modo de disparo (los que explican el arma).
func _campos_stats() -> Array[String]:
	match modo:
		Modo.ANILLO:
			return ["dano", "cadencia", "radio"]
		Modo.ONDA:
			return ["dano", "radio", "aturdir"]
		Modo.RAYO:
			return ["dano", "cadencia", "penetracion"]
		_:
			# PROYECTIL y DRON (la penetración del dron es 0 en todos sus niveles).
			return ["dano", "cadencia", "proyectiles"]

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