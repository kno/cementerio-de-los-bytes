class_name EnemyBase
extends Node2D
## Common base for all enemies (T6, Phase 3). Extracts from the Worm what is
## common: health, speed, contact damage (via spatial grid), walk animation and
## death with disintegration, register in the "world" group and support for
## elite flags (T7 minibosses).
##
## Managed by a pool (NodePool): never instantiated or freed in hot paths.
## Pool interface / common API for the spawner (T7):
##   reset(pos, stats)  -> configures the instance and activates it (ACTIVE)
##   morir()            -> forces death (disintegration sequence)
##   esta_muerto()      -> true if the instance is dying or already died
##   receive_dano(amount, critico) -> bool (true if it died this time)
##   aturdir(duracion)  -> the enemy does not move for that time (EMP Pulse)
##   reseed(seed) -> deterministic seed ("world" group)
##   iniciar(...)       -> legacy form (used by the Phase 1 spawner)
##
## Keys of `stats` (Dictionary for reset):
##   "health" (float), "speed" (float), "dano_contacto" (float),
##   "grid" (SpatialGrid), "player" (Node2D), "pool" (NodePool, optional),
##   "elite" (bool, optional: health xELITE_HEALTH_MULT, damage xELITE_DANO_MULT,
##            scale ELITE_ESCALA and glow).
##
## Signal: death(type, posicion, es_elite) — emitted on death.
## Hooks for subclasses: _actuar(delta), _mover(delta), _morir_extra(),
## _durante_death(delta), _death_completada().

signal death(type: String, posicion: Vector2, es_elite: bool)

enum Estado { LIBRE, ACTIVO, MRIENDO }

const RADIO_SEPARACION := 10.0
const MAX_VECINOS := 6
## Elite flags (minibosses per stage, T7/S2): health x8, damage x1.5,
## scale 1.5x and glow. Activated with stats["elite"] or apply_elite().
const ELITE_HEALTH_MULT := 8.0
const ELITE_DANO_MULT := 1.5
const ELITE_SPEED_MULT := 1.5
const ELITE_ESCALA := 1.5

## Identity (set by each subclass in _init).
var type := "enemy"
## tr() key of the name (es/en); used by the HUD and T7 labels.
var name_clave := ""
## Sprite prefix: assets/sprites/<id_sprites>_{walk,death}_<n>.png.
var id_sprites := "worm"
## Default stats of the type (read by the T7 spawner).
var health := 20.0
var max_health := 20.0
var speed := 40.0
var dano_contacto := 10.0
var estado := Estado.LIBRE
var es_elite := false
## Duration of the death sequence (the boss extends it).
var death_duration := 0.45
## Death sfx (name without _<n> suffix; the AudioManager picks a variant).
var sfx_death := "death"
var sfx_death_priority := 2
## Color of the disintegration particles.
var color_particulas := Color.WHITE

var _sprite: AnimatedSprite2D
var _particulas: CPUParticles2D
var _grid: SpatialGrid
var _player: Node2D
var _pool: NodePool
var _temporizador_death := 0.0
var _aturdir := 0.0 # remaining stun seconds (EMP Pulse)
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	add_to_group("world")
	_rng.randomize() # default value; the run seeds it with seed()
	_sprite = $Sprite
	_sprite.sprite_frames = _build_frames()
	_particulas = _build_particulas()
	add_child(_particulas)
	estado = Estado.LIBRE
	set_process(false) # the pool (or reset) enables it when requesting the node

## Walk/death frames from assets/sprites/<id_sprites>_<anim>_<n>.png.
func _build_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.add_animation("walk")
	sf.set_animation_loop("walk", true)
	sf.set_animation_speed("walk", 8.0)
	sf.add_animation("death")
	sf.set_animation_loop("death", false)
	sf.set_animation_speed("death", 12.0)
	for i in 4:
		sf.add_frame("walk", load("res://assets/sprites/%s_walk_%d.png" % [id_sprites, i]))
		sf.add_frame("death", load("res://assets/sprites/%s_death_%d.png" % [id_sprites, i]))
	return sf

## Pixel disintegration: burst of particles in the enemy's color.
func _build_particulas() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	var palette: Palette = GameState.PALETTE
	p.amount = 22
	p.lifetime = 0.5
	p.one_shot = true
	p.explosiveness = 1.0
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 25.0
	p.initial_velocity_max = 70.0
	p.scale_amount_min = 0.4
	p.scale_amount_max = 0.9
	p.color = color_particulas if color_particulas != Color.WHITE else palette.magenta
	p.emitting = false
	return p

## Called by GameState.new_run ("world" group) with the run's
## seed. Each pool instance has its own rng: with the same seed the
## per-node variation sequence is deterministic.
func reseed(seed: int) -> void:
	_rng.seed = seed + 202

## Common pool API: configures and activates the instance (see keys above).
func reset(pos: Vector2, stats: Dictionary) -> void:
	global_position = pos
	health = float(stats.get("health", 20.0))
	speed = float(stats.get("speed", 40.0)) * _rng.randf_range(0.85, 1.15)
	dano_contacto = float(stats.get("dano_contacto", 10.0))
	_grid = stats.get("grid")
	_player = stats.get("player")
	_pool = stats.get("pool")
	es_elite = bool(stats.get("elite", false))
	if es_elite:
		health *= ELITE_HEALTH_MULT
		dano_contacto *= ELITE_DANO_MULT
	max_health = health
	_apply_visual_elite()
	_sprite.modulate = Color.WHITE
	_sprite.self_modulate = Color.WHITE
	estado = Estado.ACTIVO
	_sprite.play("walk")
	_aturdir = 0.0
	show()
	set_process(true)
	if _grid != null:
		_grid.register(self)

## Legacy reset form (called by the Phase 1/2 spawner with positional args).
func iniciar(pos: Vector2, health_inicial: float, speed_inicial: float, dano: float,
		grid: SpatialGrid, player: Node2D, pool: NodePool) -> void:
	reset(pos, {
		"health": health_inicial, "speed": speed_inicial, "dano_contacto": dano,
		"grid": grid, "player": player, "pool": pool,
	})

## Turns the instance into an elite (miniboss) after reset: health x8,
## damage x1.5, scale 1.5x and glow. Idempotent.
func apply_elite() -> void:
	if es_elite:
		return
	es_elite = true
	speed *= ELITE_SPEED_MULT
	health *= ELITE_HEALTH_MULT
	max_health = health
	dano_contacto *= ELITE_DANO_MULT
	_apply_visual_elite()

func _apply_visual_elite() -> void:
	scale = Vector2(ELITE_ESCALA, ELITE_ESCALA) if es_elite else Vector2.ONE
	# Glow: self_modulate (independent of the death/stun tint).
	if _sprite != null:
		_sprite.self_modulate = Color(1.45, 1.35, 1.0) if es_elite else Color.WHITE

## Called by the EMP Pulse wave: the enemy does not move this time.
func aturdir(duracion: float) -> void:
	if estado != Estado.ACTIVO:
		return
	_aturdir = maxf(_aturdir, duracion)
	# "Frozen" tint preserving alpha: the Popup ghost (hidden,
	# playtest2 S2 bugfix) stays semi-transparent while the stun lasts.
	_sprite.modulate = Color(0.6, 0.9, 1.0, _sprite.modulate.a)

func _process(delta: float) -> void:
	match estado:
		Estado.ACTIVO:
			if not GameState.jugando():
				return # frozen when the run ends
			if _aturdir > 0.0:
				_aturdir -= delta
				if _aturdir <= 0.0:
					# Restore the tint preserving alpha (Popup ghost).
					_sprite.modulate = Color(1.0, 1.0, 1.0, _sprite.modulate.a)
				return # stunned: does not move
			_actuar(delta)
			_mover(delta)
		Estado.MRIENDO:
			_temporizador_death -= delta
			_durante_death(delta)
			if _temporizador_death <= 0.0:
				estado = Estado.LIBRE
				_death_completada()
				if _pool != null:
					_pool.return_(self)

## Pursuit movement toward the player + neighbor separation (grid).
func _mover(delta: float) -> void:
	var dir := _direccion_persecucion()
	if dir.length_squared() > 1.0:
		dir = dir.normalized()
	global_position += dir * speed * delta
	_sprite.flip_h = dir.x < 0.0
	if _grid != null:
		_grid.mover(self)

## Direction toward the player with separation from nearby enemies.
func _direccion_persecucion() -> Vector2:
	var dir := Vector2.ZERO
	if _player != null and is_instance_valid(_player):
		dir = _player.global_position - global_position
		if dir.length_squared() > 0.0001:
			dir = dir.normalized()
	if _grid != null:
		var cerca: Array[Node2D] = _grid.consultar_circulo(global_position, RADIO_SEPARACION)
		var usados := 0
		for o in cerca:
			if o == self:
				continue
			var alejese := global_position - o.global_position
			if alejese.length_squared() > 0.0001:
				dir += alejese.normalized() * 0.7
			usados += 1
			if usados >= MAX_VECINOS:
				break
	return dir

## Applies damage; returns true if it died this time.
func receive_dano(cantidad: float, _critico := false) -> bool:
	if estado != Estado.ACTIVO:
		return false
	health -= cantidad
	if health > 0.0:
		return false
	morir()
	return true

## Forces death: disintegration sequence + common signals and effects.
func morir() -> void:
	if estado != Estado.ACTIVO:
		return
	estado = Estado.MRIENDO
	_temporizador_death = death_duration
	if _grid != null:
		_grid.remove(self)
	_sprite.play("death")
	_sprite.modulate = Color(1.0, 0.55, 0.55) # glitch tint during death
	_particulas.restart() # pixel disintegration
	AudioManager.play_sfx(sfx_death, sfx_death_priority)
	GameState.register_kill()
	get_tree().call_group("gems", "soltar", global_position)
	_morir_extra()
	death.emit(type, global_position, es_elite)

## true if the instance is dying or already died (health <= 0).
func esta_muerto() -> bool:
	return estado == Estado.MRIENDO or health <= 0.0

# --- Hooks for subclasses (T6: popup, ransomware, boss...) -------------------

## Extra per frame in ACTIVE state (phases, spawn cycles, timers).
func _actuar(_delta: float) -> void:
	pass

## Extra on death (explosions, bonus signals...). Called inside morir().
func _morir_extra() -> void:
	pass

## Extra per frame during death (boss staggered sequences).
func _durante_death(_delta: float) -> void:
	pass

## When the death sequence ends (before returning to the pool).
func _death_completada() -> void:
	pass