extends Node2D
## Expanding wave (Pulso EMP and its evolution Blackout; also Firewall.dll's
## visual ring with 0 damage). Grows in radius and damages/stuns each
## enemy once as it reaches them, using the spatial grid.
## Managed by a NodePool: no instantiate/free in hot paths.

var _grid: SpatialGrid
var _pool: NodePool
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

## Called by GameState.new_run (group "world") with the run seed:
## wave critical rolls are deterministic in the check.
func reseed(seed: int) -> void:
	_rng.seed = seed + 606

## Called by the Arsenal when firing the wave.
func iniciar(pos: Vector2, grid: SpatialGrid, pool: NodePool, radius_max: float, \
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

## Damages (and stuns) enemies inside the wave's current radius; each
## only once (_acertados list, reused without allocating each frame).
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