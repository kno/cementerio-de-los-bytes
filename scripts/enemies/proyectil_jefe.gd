extends Node2D
## Proyectil del jefe Kernel Corrupto (T6, S2): vuelo teledirigido (giro
## limitado hacia el objetivo) u oleada radial (giro_max = 0). Impacta al
## jugador con daño directo (el jugador no está en la rejilla espacial).
## Lo gestiona el pool interno del jefe (PoolNodos): sin instantiate en
## caliente.

const RADIO_IMPACTO := 8.0
const VIDA_MAX_PROYECTIL := 5.0

var _dir := Vector2.RIGHT
var _objetivo: Node2D
var _dano := 10.0
var _velocidad := 80.0
var _giro_max := 0.0 # rad/s; 0 = vuelo recto (oleada)
var _pool: PoolNodos
var _vida_restante := 0.0
var _sprite: Sprite2D

func _ready() -> void:
	_sprite = $Sprite
	_sprite.texture = load("res://assets/sprites/proyectil_jefe.png")
	set_process(false) # el pool lo activa al pedir el nodo

## Lo llama el jefe al disparar.
func iniciar(pos: Vector2, dir: Vector2, objetivo: Node2D, dano: float,
		velocidad: float, giro_max: float, pool: PoolNodos) -> void:
	global_position = pos
	_dir = dir.normalized() if dir.length_squared() > 0.0 else Vector2.RIGHT
	_objetivo = objetivo
	_dano = dano
	_velocidad = velocidad
	_giro_max = giro_max
	_pool = pool
	_vida_restante = VIDA_MAX_PROYECTIL
	_sprite.rotation = _dir.angle()
	show()
	set_process(true)

func _process(delta: float) -> void:
	_vida_restante -= delta
	if _vida_restante <= 0.0:
		_devolver()
		return
	# Teledirección: giro limitado hacia el objetivo.
	if _giro_max > 0.0 and _objetivo != null and is_instance_valid(_objetivo):
		var hacia := _objetivo.global_position - global_position
		if hacia.length_squared() > 1.0:
			var ang := _dir.angle_to(hacia.normalized())
			_dir = _dir.rotated(clampf(ang, -_giro_max * delta, _giro_max * delta))
	global_position += _dir * _velocidad * delta
	_sprite.rotation = _dir.angle()
	# Impacto con el jugador: daño directo (RADIO_IMPACTO px).
	if _objetivo != null and is_instance_valid(_objetivo) \
			and global_position.distance_squared_to(_objetivo.global_position) <= RADIO_IMPACTO * RADIO_IMPACTO:
		if _objetivo.has_method("recibir_dano"):
			_objetivo.recibir_dano(_dano)
		_devolver()

func _devolver() -> void:
	set_process(false)
	hide()
	if _pool != null:
		_pool.devolver(self)