class_name WeaponData
extends Resource
## Data of a weapon. Ping.exe lives in resources/weapons/ping_exe.tres.
## Phase 2: each base weapon carries its 5 levels of data in `levels`
## (WeaponStats); evolutions carry 1 level. Legacy flat fields
## (damage, rate, ...) are kept as the level-1 stats for compatibility
## with the Phase 1 ping_exe.tres.

enum Modo {
	PROYECTIL,  # vuelo recto to el enemy más cercano (Ping.exe, Sudo_Strike)
	ANILLO,     # daño de aura alrededor del player (Firewall.dll)
	ONDA,       # wave expansiva que daña y aturde (Pulso EMP)
	RAYO,       # rayo/beam al enemy más cercano (Scan_Beam)
	DRON,       # drone orbital que dispara (Antivirus_Drone)
}

@export var name := "Ping.exe"
## Firing mode (see enum above).
@export var modo: Modo = Modo.PROYECTIL
## WeaponStats levels (5 in base weapons; 1 in evolutions).
@export var levels: Array[WeaponStats] = []
## Path of the 16x16 icon (HUD and level panel).
@export var icono := ""
## Path of the projectile texture (empty = Ping.exe's).
@export var texture_projectile := ""
## Name of the firing sfx (assets/audio/sfx/<name>_<n>.ogg).
@export var sfx := "disparo_ping"
## Path of the evolution (weapon+passive at max level offers it); "" if none.
@export var evoluciona_a := ""
## Id of the required passive (PassiveData.id) so the evolution shows up.
@export var passive_requerido := ""
## (Evolutions) path of the base weapon it replaces.
@export var base := ""
## Translation key (tr()) of the line explaining what the weapon does.
## The level panel shows it next to the resource's real stats.
@export var description_clave := ""

# --- Legacy fields (Phase 1): level-1 stats of Ping.exe -----------------------

## Base damage per hit.
@export_range(0.1, 200.0) var dano := 10.0
## Shots per second.
@export_range(0.1, 20.0) var cadencia := 2.0
## Projectiles per shot.
@export_range(1, 8) var projectiles := 1
## Extra enemies the projectile pierces.
@export_range(0, 8) var penetracion := 0
## Projectile speed in px/s.
@export_range(10.0, 1000.0) var speed := 190.0
@export_range(0.0, 1.0) var prob_critico := 0.15
@export_range(1.0, 5.0) var mult_critico := 2.0
## Auto-aim radius to the nearest enemy.
@export_range(20.0, 800.0) var rango := 160.0
## Color of the projectile trail/glow.
@export var color_estela := Color("00E5FF")

const ROMANOS := ["", " Mk II", " Mk III", " Mk IV", " Mk V"]

## Visible name of the weapon at a given level (scaled with "Mk II..V").
func name_for_level(level: int) -> String:
	return name + ROMANOS[clampi(level - 1, 0, ROMANOS.size() - 1)]

## How many data levels the weapon has.
func max_level() -> int:
	return maxi(1, levels.size())

## Weapon stats at a given level (1..levels.size()). If the resource has no
## levels (Phase 1 compatibility), synthesizes one from the flat fields.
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

# --- Description for the level panel (T5, S1/S4) -------------------------------

## Description of the panel option: context line (description_clave) +
## stats with the resource's real numbers (nothing hardcoded in the UI). With
## next_level > level (upgrade of an equipped weapon), each stat that changes
## shows the current → next jump; if none changes, the current values.
func description(level: int = 1, next_level: int = 0) -> String:
	var lineas: Array[String] = []
	if description_clave != "":
		lineas.append(tr(description_clave))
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
			# New option/evolution: current value of the resource.
			if _es_optional(c) and v_act == 0.0:
				continue
			lineas.append(_linea_stat(c, v_act, -1.0))
		else:
			# Upgrade: only stats that change (or all, if none changes).
			var v_sig := _stat(st_siguiente, c)
			if v_sig != v_act:
				lineas.append(_linea_stat(c, v_act, v_sig))
			elif not hay_cambio and not (_es_optional(c) and v_act == 0.0):
				lineas.append(_linea_stat(c, v_act, -1.0))
	return "\n".join(lineas)

## Relevant stats per firing mode (the ones that explain the weapon).
func _campos_stats() -> Array[String]:
	match modo:
		Modo.ANILLO:
			return ["dano", "cadencia", "radius"]
		Modo.ONDA:
			return ["dano", "radius", "aturdir"]
		Modo.RAYO:
			return ["dano", "cadencia", "penetracion"]
		_:
			# PROJECTILE and DRONE (the drone's penetration is 0 at all its levels).
			return ["dano", "cadencia", "projectiles"]

## Stats only shown when they apply (value > 0).
func _es_optional(campo: String) -> bool:
	return campo in ["radius", "aturdir", "penetracion"]

func _stat(st: WeaponStats, campo: String) -> float:
	return float(st.get(campo))

func _linea_stat(campo: String, actual: float, siguiente: float) -> String:
	var text := tr("STAT_" + campo.to_upper())
	if siguiente >= 0.0:
		return text % [_fmt_num(actual) + " → " + _fmt_num(siguiente)]
	return text % [_fmt_num(actual)]

## Integer if it is one; otherwise a decimal (avoids "2.0" when "2" is wanted).
static func _fmt_num(v: float) -> String:
	if is_equal_approx(v, round(v)):
		return str(int(round(v)))
	return str(snappedf(v, 0.1))