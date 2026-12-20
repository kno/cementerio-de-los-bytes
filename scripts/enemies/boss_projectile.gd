extends Node2D
## Kernel Corrupt boss projectile (T6, S2): homing flight (turn rate
## limited toward the target) or radial wave (giro_max = 0). Hits the
## player with direct damage (the player is not on the spatial grid).
## Managed by the boss internal pool (NodePool): no instantiate in
## hot paths.

const RADIO_IMPACTO := 8.0
const HEALTH_MAX_PROYECTIL := 5.0

var _dir := Vector2.RIGHT
var _objetivo: Node2D
var _dano := 10.0
var _speed := 80.0
var _giro_max := 0.0 # rad/s; 0 = straight flight (wave)
var _pool: NodePool
var _health_restante := 0.0
var _sprite: Sprite2D

func _ready() -> void:
	_sprite = $Sprite
	_sprite.texture = load("res://assets/sprites/boss_projectile.png")
	set_process(false) # the pool enables it when requesting the node

## Called by the boss when firing.
func iniciar(pos: Vector2, dir: Vector2, objetivo: Node2D, dano: float,
		speed: float, giro_max: float, pool: NodePool) -> void:
	global_position = pos
	_dir = dir.normalized() if dir.length_squared() > 0.0 else Vector2.RIGHT
	_objetivo = objetivo
	_dano = dano
	_speed = speed
	_giro_max = giro_max
	_pool = pool
	_health_restante = HEALTH_MAX_PROYECTIL
	_sprite.rotation = _dir.angle()
	show()
	set_process(true)

func _process(delta: float) -> void:
	_health_restante -= delta
	if _health_restante <= 0.0:
		_return_()
		return
	# Homing: turn rate limited toward the target.
	if _giro_max > 0.0 and _objetivo != null and is_instance_valid(_objetivo):
		var to := _objetivo.global_position - global_position
		if to.length_squared() > 1.0:
			var ang := _dir.angle_to(to.normalized())
			_dir = _dir.rotated(clampf(ang, -_giro_max * delta, _giro_max * delta))
	global_position += _dir * _speed * delta
	_sprite.rotation = _dir.angle()
	# Hit on the player: direct damage (RADIO_IMPACTO px).
	if _objetivo != null and is_instance_valid(_objetivo) \
			and global_position.distance_squared_to(_objetivo.global_position) <= RADIO_IMPACTO * RADIO_IMPACTO:
		if _objetivo.has_method("receive_dano"):
			_objetivo.receive_dano(_dano)
		_return_()

func _return_() -> void:
	set_process(false)
	hide()
	if _pool != null:
		_pool.return_(self)