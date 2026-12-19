extends EnemyBase
## Bug: veloz con zigzag errático (S1). Avanza hacia el jugador con una
## oscilación senoidal + saltos aleatorios de dirección: difícil de acertar
## con proyectiles rectos.

const FREC_ZIGZAG := 9.0 # rad/s de la oscilación
const AMPLITUD_ZIGZAG := 0.9 # rad de desvío máximo
const P_SALTO := 0.02 # probabilidad por frame de salto errático extra

const ESTADISTICAS := {"vida": 16.0, "velocidad": 70.0, "dano_contacto": 8.0}

var _tiempo := 0.0

func _init() -> void:
	tipo = "bug"
	nombre_clave = "ENEMIGO_BUG"
	id_sprites = "bug"
	color_particulas = GameState.PALETTE.verde

func reset(pos: Vector2, stats: Dictionary) -> void:
	super.reset(pos, stats)
	_tiempo = 0.0

func _mover(_delta: float) -> void:
	_tiempo += _delta
	var dir := _direccion_persecucion()
	dir = dir.rotated(sin(_tiempo * FREC_ZIGZAG) * AMPLITUD_ZIGZAG)
	if _rng.randf() < P_SALTO:
		dir = dir.rotated(_rng.randf_range(-1.2, 1.2))
	if dir.length_squared() > 1.0:
		dir = dir.normalized()
	global_position += dir * velocidad * _delta
	_sprite.flip_h = dir.x < 0.0
	if _grid != null:
		_grid.mover(self)