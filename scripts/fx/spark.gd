extends Node2D
## Impact spark: one-shot CPUParticles2D burst. Managed by
## a NodePool: reused with restart() on each impact, no instantiate in
## hot paths. The color is set by the weapon that hit.

var _particulas: CPUParticles2D

func _ready() -> void:
	_particulas = CPUParticles2D.new()
	_particulas.amount = 6
	_particulas.lifetime = 0.25
	_particulas.one_shot = true
	_particulas.explosiveness = 1.0
	_particulas.spread = 180.0
	_particulas.gravity = Vector2.ZERO
	_particulas.initial_velocity_min = 30.0
	_particulas.initial_velocity_max = 70.0
	_particulas.scale_amount_min = 0.3
	_particulas.scale_amount_max = 0.6
	_particulas.emitting = false
	add_child(_particulas)
	set_process(false) # no hay lógica por frame: las partículas se solas

## Called by the Arsenal/wave when hitting an enemy.
func iniciar(pos: Vector2, color: Color) -> void:
	global_position = pos
	_particulas.color = color
	_particulas.restart()
	show()