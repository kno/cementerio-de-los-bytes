extends Node2D
## Onda expansiva (Pulso EMP y su evolución Blackout; también el ring visual
## de Firewall.dll con daño 0). Crece de radius y va dañando/aturdiendo a cada
## enemy una sola vez a medida que la alcanza, usando la rejilla espacial.
## La gestiona un PoolNodos: nada de instantiate/free en caliente.

var _grid: SpatialGrid
var _pool: PoolNodos
var _radius := 0.0
var _radius_max := 40.0
var _vel := 140.0
var _dano := 0.0
var _aturdir := 0.0
var _prob_crit := 0.05
var _mult_crit := 2.0
var _color := Color("00E5FF")
var _acertados: Array[Node2D] = []
var _sprite: Sprite2D
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	add_to_group("world")
	_rng.randomize() # valor por defecto; la run lo siembra con seed()
	_sprite = $Sprite
	_sprite.texture = load("res://assets/sprites/wave_ring.png")
	set_process(false) # el pool lo activa al request el node

## Lo llama GameState.new_run (grupo "world") con la seed de la
## run: las tiradas de crítico de la wave son deterministas en el check.
func reseed(seed: int) -> void:
	_rng.seed = seed + 606

## Lo llama el Arsenal al disparar la wave.
func iniciar(pos: Vector2, grid: SpatialGrid, pool: PoolNodos, radius_max: float, \
		vel: float, dano: float, aturdir: float, color: Color, \
		prob_crit: float, mult_crit: float) -> void:
	global_position = pos
	_grid = grid
	_pool = pool
	_radius_max = radius_max
	_vel = vel
	_dano = dano
	_aturdir = aturdir
	_prob_crit = prob_crit
	_mult_crit = mult_crit
	_color = color
	_radius = 2.0
	_acertados.clear()
	_sprite.modulate = Color(color.r, color.g, color.b, 0.9)
	_sprite.scale = Vector2.ONE * (_radius / 8.0)
	show()
	set_process(true)

func _process(delta: float) -> void:
	_radius += _vel * delta
	_sprite.scale = Vector2.ONE * (_radius / 8.0)
	if _dano > 0.0 and _grid != null:
		_danar_cerca()
	if _radius >= _radius_max:
		_return_()

## Daña (y aturde) los enemies dentro del radius actual de la wave; cada uno
## sólo una vez (lista _acertados, reutilizada sin asignar cada frame).
func _danar_cerca() -> void:
	var cerca: Array[Node2D] = _grid.consultar_circulo(global_position, _radius)
	for e in cerca:
		if e in _acertados or not e.has_method("receive_dano"):
			continue
		_acertados.append(e)
		var critico := _rng.randf() < _prob_crit
		var dano := _dano * (_mult_crit if critico else 1.0)
		e.receive_dano(dano, critico)
		if _aturdir > 0.0 and e.has_method("aturdir"):
			e.aturdir(_aturdir)
		AudioManager.play_sfx("impacto", 2)
		var numeros := get_tree().get_first_node_in_group("numeros")
		if numeros != null:
			numeros.display(e.global_position, str(int(round(dano))), "critico" if critico else "normal")

func _return_() -> void:
	_sprite.scale = Vector2.ONE
	_acertados.clear()
	if _pool != null:
		_pool.return_(self)
	else:
		set_process(false)
		hide()