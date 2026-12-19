extends Node2D
## Onda expansiva (Pulso EMP y su evolución Blackout; también el anillo visual
## de Firewall.dll con daño 0). Crece de radio y va dañando/aturdiendo a cada
## enemigo una sola vez a medida que la alcanza, usando la rejilla espacial.
## La gestiona un PoolNodos: nada de instantiate/free en caliente.

var _grid: SpatialGrid
var _pool: PoolNodos
var _radio := 0.0
var _radio_max := 40.0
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
	add_to_group("mundo")
	_rng.randomize() # valor por defecto; la partida lo siembra con sembrar()
	_sprite = $Sprite
	_sprite.texture = load("res://assets/sprites/onda_anillo.png")
	set_process(false) # el pool lo activa al pedir el nodo

## Lo llama GameState.nueva_partida (grupo "mundo") con la semilla de la
## partida: las tiradas de crítico de la onda son deterministas en el check.
func sembrar(semilla: int) -> void:
	_rng.seed = semilla + 606

## Lo llama el Arsenal al disparar la onda.
func iniciar(pos: Vector2, grid: SpatialGrid, pool: PoolNodos, radio_max: float, \
		vel: float, dano: float, aturdir: float, color: Color, \
		prob_crit: float, mult_crit: float) -> void:
	global_position = pos
	_grid = grid
	_pool = pool
	_radio_max = radio_max
	_vel = vel
	_dano = dano
	_aturdir = aturdir
	_prob_crit = prob_crit
	_mult_crit = mult_crit
	_color = color
	_radio = 2.0
	_acertados.clear()
	_sprite.modulate = Color(color.r, color.g, color.b, 0.9)
	_sprite.scale = Vector2.ONE * (_radio / 8.0)
	show()
	set_process(true)

func _process(delta: float) -> void:
	_radio += _vel * delta
	_sprite.scale = Vector2.ONE * (_radio / 8.0)
	if _dano > 0.0 and _grid != null:
		_danar_cerca()
	if _radio >= _radio_max:
		_devolver()

## Daña (y aturde) los enemigos dentro del radio actual de la onda; cada uno
## sólo una vez (lista _acertados, reutilizada sin asignar cada frame).
func _danar_cerca() -> void:
	var cerca: Array[Node2D] = _grid.consultar_circulo(global_position, _radio)
	for e in cerca:
		if e in _acertados or not e.has_method("recibir_dano"):
			continue
		_acertados.append(e)
		var critico := _rng.randf() < _prob_crit
		var dano := _dano * (_mult_crit if critico else 1.0)
		e.recibir_dano(dano, critico)
		if _aturdir > 0.0 and e.has_method("aturdir"):
			e.aturdir(_aturdir)
		AudioManager.play_sfx("impacto", 2)
		var numeros := get_tree().get_first_node_in_group("numeros")
		if numeros != null:
			numeros.mostrar(e.global_position, str(int(round(dano))), "critico" if critico else "normal")

func _devolver() -> void:
	_sprite.scale = Vector2.ONE
	_acertados.clear()
	if _pool != null:
		_pool.devolver(self)
	else:
		set_process(false)
		hide()