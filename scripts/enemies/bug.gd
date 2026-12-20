extends EnemyBase
## Bug: fast with erratic zigzag (S1). Advances toward the player with a
## sinusoidal oscillation + random direction jumps: hard to hit with
## straight projectiles.

const FREC_ZIGZAG := 9.0 # rad/s of the oscillation
const AMPLITUD_ZIGZAG := 0.9 # rad of maximum deviation
const P_SALTO := 0.02 # per-frame probability of an extra erratic jump

const ESTADISTICAS := {"health": 16.0, "speed": 70.0, "dano_contacto": 8.0}

var _time := 0.0

func _init() -> void:
	type = "bug"
	name_clave = "ENEMY_BUG"
	id_sprites = "bug"
	color_particulas = GameState.PALETTE.verde

func reset(pos: Vector2, stats: Dictionary) -> void:
	super.reset(pos, stats)
	_time = 0.0

func _mover(_delta: float) -> void:
	_time += _delta
	var dir := _direccion_persecucion()
	dir = dir.rotated(sin(_time * FREC_ZIGZAG) * AMPLITUD_ZIGZAG)
	if _rng.randf() < P_SALTO:
		dir = dir.rotated(_rng.randf_range(-1.2, 1.2))
	if dir.length_squared() > 1.0:
		dir = dir.normalized()
	global_position += dir * speed * _delta
	_sprite.flip_h = dir.x < 0.0
	if _grid != null:
		_grid.mover(self)