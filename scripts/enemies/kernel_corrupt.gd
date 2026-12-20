extends EnemyBase
## Kernel Corrupt: final boss (T6, S2). High health, attack phases by % of
## health and death with its own sequence.
##
## For the boss bar (T7):
##   max_health / health       -> current and max health (inherited from EnemyBase)
##   health_fraction()       -> health / max_health (0..1)
##   fase                  -> 1..3 (by health thresholds)
##   signal health_changed(health, max_health)
##   signal fase_cambiada(fase_nueva)
##   signal boss_dead(posicion)  -> when the death sequence ends
##
## Phases (by remaining health fraction):
##   1 (> UMBRAL_FASE2): bursts of homing projectiles.
##   2..3: radial waves and charges are added (telegraph + charge).
##   3 (<= UMBRAL_FASE3): fury, everything faster.
## Projectiles come from the internal pool PoolProyectiles (no instantiate in
## hot paths). Death is a sequence of staggered explosions.

signal health_changed(health: float, max_health: float)
signal fase_cambiada(fase_nueva: int)
signal boss_dead(posicion: Vector2)

enum Embestida { NINGUNA, TELEGRAFIA, CARGA }

const HEALTH_JEFE := 1500.0
const UMBRAL_FASE2 := 0.6 # <= 60 % health -> phase 2
const UMBRAL_FASE3 := 0.3 # <= 30 % health -> phase 3 (fury)
const DURACION_MUERTE_JEFE := 2.2
const INTERVALO_RAFAGA := 1.5
const INTERVALO_OLEADA := 2.4
const INTERVALO_EMBESTIDA := 4.5
const DURACION_TELEGRAFIA := 0.5
const DURACION_CARGA := 0.7
const MULT_CARGA := 3.2
const DANO_PROYECTIL := 12.0
const VELOCIDAD_PROYECTIL := 85.0
const GIRO_MAXIMO := 2.6 # rad/s of the homing projectiles
const INTERVALO_EXPLOSION := 0.35

var fase := 1
## Internal projectile pool (PoolProyectiles node of the scene).
var _pool_projectiles: NodePool
var _temporizador_rafaga := 0.0
var _temporizador_oleada := 0.0
var _temporizador_embestida := 0.0
var _estado_embestida := Embestida.NINGUNA
var _t_embestida := 0.0
var _dir_embestida := Vector2.RIGHT
var _temporizador_explosion := 0.0

func _init() -> void:
	type = "kernel_corrupt"
	name_clave = "BOSS_KERNEL_CORRUPT"
	id_sprites = "kernel_corrupt"
	sfx_death = "roar_boss"
	sfx_death_priority = 5

func reset(pos: Vector2, stats: Dictionary) -> void:
	var s := stats.duplicate()
	if not s.has("health"):
		s["health"] = HEALTH_JEFE
	super.reset(pos, s)
	speed = maxf(speed, 62.0)  # boss visible: corre más que el ritmo de fuga
	death_duration = DURACION_MUERTE_JEFE
	fase = 1
	_temporizador_rafaga = 1.0
	_temporizador_oleada = 1.6
	_temporizador_embestida = 2.5
	_estado_embestida = Embestida.NINGUNA
	_t_embestida = 0.0
	_temporizador_explosion = 0.0
	_pool_projectiles = get_node_or_null("PoolProyectiles")
	health_changed.emit(health, max_health)

## Remaining health fraction (0..1); used by the T7 boss bar.
func health_fraction() -> float:
	return health / max_health if max_health > 0.0 else 0.0

func receive_dano(cantidad: float, critico := false) -> bool:
	var murio := super.receive_dano(cantidad, critico)
	if murio:
		return true
	health_changed.emit(health, max_health)
	# Phase transition by % of health (only toward worse).
	var fraccion := health_fraction()
	var fase_nueva := 1
	if fraccion <= UMBRAL_FASE3:
		fase_nueva = 3
	elif fraccion <= UMBRAL_FASE2:
		fase_nueva = 2
	if fase_nueva != fase:
		fase = fase_nueva
		fase_cambiada.emit(fase)
		AudioManager.play_sfx("roar_boss", 5)
	return false

func _actuar(delta: float) -> void:
	_temporizador_rafaga -= delta
	_temporizador_oleada -= delta
	_temporizador_embestida -= delta
	match fase:
		1: # bursts of homing projectiles
			if _temporizador_rafaga <= 0.0:
				_temporizador_rafaga = INTERVALO_RAFAGA
				_disparar(3, false)
		2: # radial waves + charges
			if _temporizador_rafaga <= 0.0:
				_temporizador_rafaga = INTERVALO_RAFAGA * 0.85
				_disparar(8, true)
			if _temporizador_embestida <= 0.0:
				_temporizador_embestida = INTERVALO_EMBESTIDA
				_iniciar_embestida()
		3: # fury: bursts + waves + charges, everything faster
			if _temporizador_rafaga <= 0.0:
				_temporizador_rafaga = INTERVALO_RAFAGA * 0.6
				_disparar(4, false)
			if _temporizador_oleada <= 0.0:
				_temporizador_oleada = INTERVALO_OLEADA * 0.6
				_disparar(10, true)
			if _temporizador_embestida <= 0.0:
				_temporizador_embestida = INTERVALO_EMBESTIDA * 0.7
				_iniciar_embestida()

func _iniciar_embestida() -> void:
	_estado_embestida = Embestida.TELEGRAFIA
	_t_embestida = DURACION_TELEGRAFIA
	AudioManager.play_sfx("boss_shot", 4)

func _mover(_delta: float) -> void:
	if _estado_embestida == Embestida.NINGUNA:
		super._mover(_delta) # slow pursuit
		return
	if _estado_embestida == Embestida.TELEGRAFIA:
		_t_embestida -= _delta
		_sprite.modulate = Color(1.0, 0.5, 0.5) # charge notice
		if _t_embestida <= 0.0:
			_estado_embestida = Embestida.CARGA
			_t_embestida = DURACION_CARGA
			_dir_embestida = _direccion_to_player()
	else: # CARGA
		_t_embestida -= _delta
		global_position += _dir_embestida * speed * MULT_CARGA * _delta
		if _t_embestida <= 0.0:
			_estado_embestida = Embestida.NINGUNA
			_sprite.modulate = Color.WHITE
	if _grid != null:
		_grid.mover(self)

func _direccion_to_player() -> Vector2:
	if _player != null and is_instance_valid(_player):
		var d := _player.global_position - global_position
		if d.length_squared() > 0.0001:
			return d.normalized()
	return Vector2.RIGHT

## Fires projectiles from the internal pool. `radial`: circular wave
## (straight flight); otherwise a homing burst toward the player.
func _disparar(cantidad: int, radial: bool) -> void:
	if _pool_projectiles == null:
		return
	var base_dir := _direccion_to_player()
	for i in cantidad:
		var p = _pool_projectiles.request()
		if p == null:
			return # pool exhausted: no instantiate in hot paths
		var dir: Vector2
		if radial:
			dir = Vector2.from_angle(TAU * float(i) / float(cantidad))
		else:
			dir = base_dir.rotated(_rng.randf_range(-0.35, 0.35))
		p.call("iniciar", global_position, dir, _player, DANO_PROYECTIL,
				VELOCIDAD_PROYECTIL, 0.0 if radial else GIRO_MAXIMO, _pool_projectiles)
	AudioManager.play_sfx("boss_shot", 3)

# --- Death with sequence: staggered explosions + boss_dead signal --------

func _morir_extra() -> void:
	_audio_rugido()
	_temporizador_explosion = 0.1

func _durante_death(delta: float) -> void:
	_temporizador_explosion -= delta
	if _temporizador_explosion <= 0.0:
		_temporizador_explosion = INTERVALO_EXPLOSION
		# Staggered explosion: particle burst with random offset.
		_particulas.position = Vector2(_rng.randf_range(-9.0, 9.0), _rng.randf_range(-9.0, 9.0))
		_particulas.amount = 30
		_particulas.initial_velocity_max = 95.0
		_particulas.restart()
		AudioManager.play_sfx("explosion_trojan", 5)
		AudioManager.play_sfx("impacto", 4)
		AudioManager.duck(-6.0, 0.05, 0.2, 0.3)

func _death_completada() -> void:
	_particulas.position = Vector2.ZERO
	boss_dead.emit(global_position)

func _audio_rugido() -> void:
	AudioManager.play_sfx("roar_boss", 6)
	AudioManager.duck(-8.0, 0.1, 0.5, 0.6)