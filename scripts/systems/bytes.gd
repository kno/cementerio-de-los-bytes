extends Node2D
## Bytes: gems de XP que sueltan los worms. Recogida con imán (radius),
## encadenado que sube el tono del sfx de byte y XP con curva en GameState
## (señal level_up; la pantalla de mejoras es fase 2).

const POOL := 256
const RADIO_IMAN_BASE := 42.0
const RADIO_RECOGIDA := 7.0
const VEL_IMAN := 170.0
const VEL_SOLTADA := 60.0
const CADENA_VENTANA := 1.6
const TONO_PASO := 0.05
const TONO_MAX := 1.55

var _player: Node2D
var _texture: Texture2D
var _gems: Array[Node2D] = [] # gems activas
var _libres: Array[Node2D] = []
var _speeds := {} # Node2D -> Vector2 (residual de la suelta)
var _cadena := 0
var _time_cadena := 0.0
var _rng := RandomNumberGenerator.new()

func configurar(player: Node2D) -> void:
	_player = player

func _ready() -> void:
	add_to_group("world")
	_rng.randomize() # valor por defecto; la run lo siembra con seed()
	add_to_group("gems")
	_texture = load("res://assets/sprites/byte_gem.png")
	# Pool pre-instanciado de gems (sin instantiate en caliente).
	for i in POOL:
		var g := Node2D.new()
		var s := Sprite2D.new()
		s.texture = _texture
		g.add_child(s)
		g.hide()
		add_child(g)
		_libres.append(g)

## Lo llama GameState.new_run (grupo "world") con la seed de la
## run: variación de la suelta de gems determinista en el check.
func reseed(seed: int) -> void:
	_rng.seed = seed + 303

## Suelta una gem en pos (lo llama el worm al morir).
func soltar(pos: Vector2) -> void:
	if _libres.is_empty():
		return
	var g: Node2D = _libres.pop_back()
	g.global_position = pos + Vector2(_rng.randf_range(-4.0, 4.0), _rng.randf_range(-4.0, 4.0))
	g.show()
	_speeds[g] = Vector2.from_angle(_rng.randf() * TAU) * VEL_SOLTADA * _rng.randf_range(0.4, 1.0)
	_gems.append(g)

func _process(delta: float) -> void:
	if _time_cadena > 0.0:
		_time_cadena -= delta
		if _time_cadena <= 0.0:
			_cadena = 0 # el encadenado se rompe si pasan demasiado time
	if _player == null or not is_instance_valid(_player):
		return
	# El radius de imán lo amplía el passive SSD (magnet_mult del player).
	var magnet = _player.get("magnet_mult")
	var radius_magnet := RADIO_IMAN_BASE * (float(magnet) if magnet != null else 1.0)
	var objetivo := _player.global_position
	for i in range(_gems.size() - 1, -1, -1):
		var g: Node2D = _gems[i]
		var to := objetivo - g.global_position
		var d := to.length()
		if d <= RADIO_RECOGIDA:
			_recoger(g, i)
		elif d <= radius_magnet:
			# Imán: acelera cuanto más cerca está la gem.
			var paso := VEL_IMAN * delta * (1.0 + (radius_magnet - d) / radius_magnet)
			g.global_position += to / d * paso
			_speeds.erase(g)
		else:
			var v: Vector2 = _speeds.get(g, Vector2.ZERO)
			g.global_position += v * delta
			v *= 0.9 # fricción de la suelta
			if v.length_squared() < 4.0:
				_speeds.erase(g)
			else:
				_speeds[g] = v

func _recoger(g: Node2D, index: int) -> void:
	_gems.remove_at(index)
	_speeds.erase(g)
	g.hide()
	_libres.append(g)
	_cadena += 1
	_time_cadena = CADENA_VENTANA
	# El tono del sfx sube con la chain (se limita para no chillar).
	var tono := minf(1.0 + (_cadena - 1) * TONO_PASO, TONO_MAX)
	AudioManager.play_sfx("byte", 2, 0.02, 0.0, tono)
	GameState.gain_xp(1) # la curva de XP y level_up viven en GameState