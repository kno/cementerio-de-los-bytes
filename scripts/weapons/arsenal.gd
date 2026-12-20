class_name Arsenal
extends Node2D
## Arsenal equipado (Fase 2): weapons y passives del player.
## - Dispara all las weapons con sus propios enfriamientos, usando la rejilla
##   espacial para TODAS las consultas weapon<->enemy y los pools de
##   projectiles/waves/sparks (nada de instantiate/free en caliente).
## - Agrega los efectos acumulativos de los passives sobre las estadísticas
##   (daño, cadencia, speed de projectile, penetración, projectiles extra,
##   radius de imán y health máxima).
## - Aplica evoluciones (weapon base + passive requerido al level máximo).
## Se autoequipa Ping.exe al entrar al árbol.

signal arsenal_cambiado
signal stats_cambiados
signal health_ganada(cantidad: float)

const MAX_ARMAS := 6
const MAX_PASIVOS := 6
const RUTA_PING := "res://resources/weapons/ping_exe.tres"
const VELOCIDAD_DRON := 2.4 # rad/s de órbita del Antivirus_Drone
const DURACION_RAYO := 0.12 # s que se ve el beam de Scan_Beam

var weapons: Array = [] # [{data: WeaponData, path: String, level: int, cooldown: float}]
var passives: Array = [] # [{data: PassiveData, path: String, level: int}]

# Estadísticas agregadas de los passives (se recalculan al cambiar el arsenal).
var dano_mult := 1.0
var cadencia_mult := 1.0
var vel_proj_mult := 1.0
var projectiles_bonus := 0
var penetracion_bonus := 0
var magnet_mult := 1.0
var max_health_bonus := 0.0

var _grid: SpatialGrid
var _projectiles: NodePool
var _waves: NodePool
var _sparks: NodePool
var _drone: Sprite2D
var _rayo: Line2D
var _rayo_t := 0.0
## Dirección y alcance del rayo active: mientras _rayo_t > 0 el origin del
## beam se re-escribe cada tick desde la posición actual del player
## (bugfix cementerio S2: antes el origin se fijaba al disparar).
var _rayo_dir := Vector2.ZERO
var _rayo_rango := 0.0
var _drone_ang := 0.0
var _acertados_tmp: Array[Node2D] = []
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_aplicar_tienda()
	add_to_group("arsenal")
	add_to_group("world")
	_rng.randomize() # valor por defecto; la run lo siembra con seed()
	# Visuales persistentes creados aquí una sola vez (no en caliente).
	_drone = Sprite2D.new()
	_drone.visible = false
	_drone.texture = load("res://assets/sprites/projectile_drone.png")
	add_child(_drone)
	_rayo = Line2D.new()
	_rayo.top_level = true # los puntos van en coordenadas de world
	_rayo.width = 2.0
	_rayo.visible = false
	add_child(_rayo)
	# Arsenal inicial: Ping.exe.
	_add_weapon(load(RUTA_PING))

## Lo llama GameState.new_run (grupo "world") con la seed de la
## run: las tiradas de crítico de ring/rayo son deterministas en el check.
func reseed(seed: int) -> void:
	_rng.seed = seed + 505

## Lo llama player.gd al configurar la run.
func configurar(grid: SpatialGrid, projectiles: NodePool, waves: NodePool, sparks: NodePool) -> void:
	_grid = grid
	_projectiles = projectiles
	_waves = waves
	_sparks = sparks

# --- Equipado ------------------------------------------------------------------

func _has_weapon(path: String) -> bool:
	for a in weapons:
		if str(a.get("path", "")) == path:
			return true
	return false

func add_weapon(data: WeaponData) -> bool:
	if data == null or _has_weapon(data.resource_path) or weapons.size() >= MAX_ARMAS:
		return false
	_add_weapon(data)
	return true

func _add_weapon(data: WeaponData) -> void:
	weapons.append({"data": data, "path": data.resource_path, "level": 1, "cooldown": 0.0})
	_recompute()
	arsenal_cambiado.emit()

func raise_weapon(data: WeaponData) -> bool:
	for a in weapons:
		if a.data == data and int(a.level) < data.max_level():
			a.level = int(a.level) + 1
			arsenal_cambiado.emit()
			return true
	return false

func add_passive(data: PassiveData) -> bool:
	if data == null or passives.size() >= MAX_PASIVOS:
		return false
	for p in passives:
		if p.data == data:
			return false # ya equipado: use raise_passive
	passives.append({"data": data, "path": data.resource_path, "level": 1})
	_recompute()
	arsenal_cambiado.emit()
	return true

func raise_passive(data: PassiveData) -> bool:
	for p in passives:
		if p.data == data and int(p.level) < data.max_level:
			p.level = int(p.level) + 1
			_recompute()
			arsenal_cambiado.emit()
			return true
	return false

## Evolución: reemplaza el weapon base por su evolución (manhas el hueco).
func apply_evolucion(evo: WeaponData) -> bool:
	if evo == null:
		return false
	for i in weapons.size():
		var a: Dictionary = weapons[i]
		if str(a.data.evoluciona_a) == evo.resource_path:
			weapons[i] = {"data": evo, "path": evo.resource_path, "level": 1, "cooldown": 0.0}
			_recompute()
			arsenal_cambiado.emit()
			return true
	return false

## Resumen para el roll: [{path, level, max_level}, ...].
func weapons_resumen() -> Array:
	var out: Array = []
	for a in weapons:
		out.append({"path": a.path, "level": a.level, "max_level": a.data.max_level()})
	return out

func passives_resumen() -> Array:
	var out: Array = []
	for p in passives:
		out.append({"path": p.path, "level": p.level, "max_level": p.data.max_level})
	return out

## Evolución lista para ofrecerse (weapon base + passive al máximo); null si no.
func evolucion_lista():
	for a in weapons:
		var d: WeaponData = a.data
		if str(d.evoluciona_a) == "" or int(a.level) < d.max_level():
			continue
		if _passive_al_max(str(d.passive_requerido)):
			return load(d.evoluciona_a)
	return null

func _passive_al_max(id: String) -> bool:
	if id == "":
		return false
	for p in passives:
		var pd: PassiveData = p.data
		if pd.id == id and int(p.level) >= pd.max_level:
			return true
	return false

# --- Estadísticas agregadas ------------------------------------------------------

func _recompute() -> void:
	dano_mult = 1.0
	cadencia_mult = 1.0
	vel_proj_mult = 1.0
	projectiles_bonus = 0
	penetracion_bonus = 0
	magnet_mult = 1.0
	var health_nuevo := 0.0
	for p in passives:
		var pd: PassiveData = p.data
		var level := int(p.level)
		_apply_efecto(pd.efecto, pd.valor * level)
		if pd.efecto == PassiveData.Efecto.HEALTH_MAX:
			health_nuevo += pd.valor * level
		_apply_efecto(pd.efecto_secundario, pd.valor_secundario * level)
		if pd.efecto_secundario == PassiveData.Efecto.HEALTH_MAX:
			health_nuevo += pd.valor_secundario * level
	var delta_health := health_nuevo - max_health_bonus
	max_health_bonus = health_nuevo
	if delta_health > 0.0:
		health_ganada.emit(delta_health)
	stats_cambiados.emit()

func _apply_efecto(efecto: int, valor: float) -> void:
	match efecto:
		PassiveData.Efecto.CADENCIA:
			cadencia_mult += valor
		PassiveData.Efecto.VEL_PROYECTIL:
			vel_proj_mult += valor
		PassiveData.Efecto.RADIO_IMAN:
			magnet_mult += valor
		PassiveData.Efecto.PROYECTILES:
			projectiles_bonus += int(valor)
		PassiveData.Efecto.PENETRACION:
			penetracion_bonus += int(valor)
		PassiveData.Efecto.DANO:
			dano_mult += valor
		_:
			pass # NINGUNO y HEALTH_MAX (la health se agrega aparte)

# --- Disparo ---------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not GameState.jugando() or _grid == null or weapons.is_empty():
		return
	_drone_ang += delta * VELOCIDAD_DRON
	if _rayo_t > 0.0:
		_rayo_t -= delta
		if _rayo_t <= 0.0:
			_rayo.visible = false
		else:
			# Bugfix cementerio S2: el origin del rayo sigue al player
			# mientras el rayo está active (antes quedaba fijo al disparo).
			_rayo.points = PackedVector2Array([global_position, \
					global_position + _rayo_dir * _rayo_rango])
	for i in weapons.size():
		var entry: Dictionary = weapons[i]
		var data: WeaponData = entry.data
		entry.cooldown = float(entry.cooldown) - delta * cadencia_mult
		if float(entry.cooldown) > 0.0:
			continue
		var st := data.stats_de(int(entry.level)).duplicate() as WeaponStats
		match data.modo:
			WeaponData.Modo.PROYECTIL:
				if _disparo_projectile(entry, st):
					entry.cooldown = 1.0 / maxf(0.05, st.cadencia)
			WeaponData.Modo.ANILLO:
				if _disparo_ring(entry, st):
					entry.cooldown = 1.0 / maxf(0.05, st.cadencia)
			WeaponData.Modo.ONDA:
				if _disparo_wave(entry, st):
					entry.cooldown = 1.0 / maxf(0.05, st.cadencia)
			WeaponData.Modo.RAYO:
				if _disparo_rayo(entry, st):
					entry.cooldown = 1.0 / maxf(0.05, st.cadencia)
			WeaponData.Modo.DRON:
				if _disparo_drone(entry, st):
					entry.cooldown = 1.0 / maxf(0.05, st.cadencia)

## PROYECTIL: vuelo recto al enemy más cercano (Ping.exe, Sudo_Strike).
func _disparo_projectile(entry: Dictionary, st: WeaponStats) -> bool:
	if _projectiles == null:
		return false
	var objetivo := _grid.mas_cercano(global_position, st.rango)
	if objetivo == null:
		return false
	var data: WeaponData = entry.data
	var n := maxi(1, int(st.projectiles) + projectiles_bonus)
	var base_ang := (objetivo.global_position - global_position).angle()
	var texture := _texture_projectile(data)
	for i in n:
		var ang := base_ang + (float(i) - float(n - 1) / 2.0) * 0.14
		var p = _projectiles.request() # Variant: el type real lo conoce el weapon
		if p == null:
			break
		p.iniciar(global_position, Vector2.from_angle(ang), st, dano_mult, \
				vel_proj_mult, penetracion_bonus, _grid, _projectiles, texture)
	AudioManager.play_sfx(data.sfx, 3)
	return true

## ANILLO: daño de aura alrededor del player + ring visual.
func _disparo_ring(entry: Dictionary, st: WeaponStats) -> bool:
	var cerca: Array[Node2D] = _grid.consultar_circulo(global_position, st.radius)
	if cerca.is_empty():
		return false
	var dano := st.dano * dano_mult
	for e in cerca:
		if not e.has_method("receive_dano"):
			continue
		var critico := _rng.randf() < st.prob_critico
		e.receive_dano(dano * (st.mult_critico if critico else 1.0), critico)
		_show_numero(e.global_position, dano * (st.mult_critico if critico else 1.0), critico)
		_request_spark(e.global_position, st.color)
	_request_wave(global_position, st.color, st.radius, 260.0, 0.0, 0.0, st)
	AudioManager.play_sfx(entry.data.sfx, 3)
	return true

## ONDA: wave expansiva que daña y aturde (el daño lo aplica OndaEfecto).
func _disparo_wave(entry: Dictionary, st: WeaponStats) -> bool:
	if _waves == null:
		return false
	if _grid.mas_cercano(global_position, st.rango * 1.3) == null:
		return false # sin enemies cerca: no se desperdicia la wave
	_request_wave(global_position, st.color, st.radius, 140.0, st.dano * dano_mult, st.aturdir, st)
	AudioManager.play_sfx(entry.data.sfx, 3)
	return true

## RAYO: beam al enemy más cercano; atraviesa hasta penetración enemies.
func _disparo_rayo(entry: Dictionary, st: WeaponStats) -> bool:
	var objetivo := _grid.mas_cercano(global_position, st.rango)
	if objetivo == null:
		return false
	var dir := (objetivo.global_position - global_position).normalized()
	var max_hits := 1 + int(st.penetracion) + penetracion_bonus
	_acertados_tmp.clear()
	var hits := 0
	var pasos := int(st.rango / 8.0)
	for k in pasos:
		var p := global_position + dir * float(k) * 8.0
		var cerca: Array[Node2D] = _grid.consultar_circulo(p, 5.0)
		for e in cerca:
			if e in _acertados_tmp or not e.has_method("receive_dano"):
				continue
			_acertados_tmp.append(e)
			var critico := _rng.randf() < st.prob_critico
			var dano := st.dano * dano_mult * (st.mult_critico if critico else 1.0)
			e.receive_dano(dano, critico)
			_show_numero(e.global_position, dano, critico)
			hits += 1
			if hits >= max_hits:
				break
		if hits >= max_hits:
			break
	# Visual: beam corto to la dirección; el origin seguirá al player
	# cada tick mientras el beam esté active (bloque _physics_process).
	_rayo_dir = dir
	_rayo_rango = st.rango
	_rayo.points = PackedVector2Array([global_position, global_position + dir * st.rango])
	_rayo.default_color = st.color
	_rayo.visible = true
	_rayo_t = DURACION_RAYO
	AudioManager.play_sfx(entry.data.sfx, 3)
	return true

## DRON: drone orbital que dispara al enemy más cercano.
func _disparo_drone(entry: Dictionary, st: WeaponStats) -> bool:
	if _projectiles == null:
		return false
	var data: WeaponData = entry.data
	var radius_orbit := st.radius if st.radius > 1.0 else 26.0
	var pos_drone := global_position + Vector2.from_angle(_drone_ang) * radius_orbit
	_drone.global_position = pos_drone
	_drone.visible = true
	var objetivo := _grid.mas_cercano(pos_drone, st.rango)
	if objetivo == null:
		return false
	var n := maxi(1, int(st.projectiles) + projectiles_bonus)
	var base_ang := (objetivo.global_position - pos_drone).angle()
	var texture := _texture_projectile(data)
	for i in n:
		var ang := base_ang + (float(i) - float(n - 1) / 2.0) * 0.14
		var p = _projectiles.request() # Variant: el type real lo conoce el weapon
		if p == null:
			break
		p.iniciar(pos_drone, Vector2.from_angle(ang), st, dano_mult, \
				vel_proj_mult, penetracion_bonus, _grid, _projectiles, texture)
	AudioManager.play_sfx(data.sfx, 3)
	return true

# --- Auxiliares --------------------------------------------------------------------

func _texture_projectile(data: WeaponData) -> Texture2D:
	if str(data.texture_projectile) == "":
		return null
	return load(data.texture_projectile) as Texture2D

func _request_wave(pos: Vector2, color: Color, radius_max: float, vel: float, \
		dano: float, aturdir: float, st: WeaponStats) -> void:
	if _waves == null:
		return
	var o = _waves.request() # Variant: el type real lo conoce OndaEfecto
	if o == null:
		return
	o.iniciar(pos, _grid, _waves, radius_max, vel, dano, aturdir, color, \
			st.prob_critico, st.mult_critico)

func _request_spark(pos: Vector2, color: Color) -> void:
	if _sparks == null:
		return
	var c = _sparks.request() # Variant: el type real lo conoce Chispa
	if c == null:
		return
	c.iniciar(pos, color)

func _show_numero(pos_world: Vector2, dano: float, critico: bool) -> void:
	var numeros := get_tree().get_first_node_in_group("numeros")
	if numeros != null:
		numeros.display(pos_world, str(int(round(dano))), "critico" if critico else "normal")

## Phase 4 T16: shop damage upgrade scales dano_mult at run start.
func _aplicar_tienda() -> void:
	var sm = get_node_or_null("/root/SaveManager")
	if sm == null:
		return
	dano_mult *= 1.0 + 0.05 * float(sm.get_shop_level("dano"))
	var ch = CharacterDataLoader.load_character(str(sm.get_character()))
	if ch != null:
		dano_mult *= float(ch.dano_mult)
