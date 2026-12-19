extends Node2D
## Bytes: gemas de XP que sueltan los gusanos. Recogida con imán (radio),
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

var _jugador: Node2D
var _textura: Texture2D
var _gemas: Array[Node2D] = [] # gemas activas
var _libres: Array[Node2D] = []
var _velocidades := {} # Node2D -> Vector2 (residual de la suelta)
var _cadena := 0
var _tiempo_cadena := 0.0
var _rng := RandomNumberGenerator.new()

func configurar(jugador: Node2D) -> void:
	_jugador = jugador

func _ready() -> void:
	add_to_group("mundo")
	_rng.randomize() # valor por defecto; la partida lo siembra con sembrar()
	add_to_group("gemas")
	_textura = load("res://assets/sprites/byte_gema.png")
	# Pool pre-instanciado de gemas (sin instantiate en caliente).
	for i in POOL:
		var g := Node2D.new()
		var s := Sprite2D.new()
		s.texture = _textura
		g.add_child(s)
		g.hide()
		add_child(g)
		_libres.append(g)

## Lo llama GameState.nueva_partida (grupo "mundo") con la semilla de la
## partida: variación de la suelta de gemas determinista en el check.
func sembrar(semilla: int) -> void:
	_rng.seed = semilla + 303

## Suelta una gema en pos (lo llama el gusano al morir).
func soltar(pos: Vector2) -> void:
	if _libres.is_empty():
		return
	var g: Node2D = _libres.pop_back()
	g.global_position = pos + Vector2(_rng.randf_range(-4.0, 4.0), _rng.randf_range(-4.0, 4.0))
	g.show()
	_velocidades[g] = Vector2.from_angle(_rng.randf() * TAU) * VEL_SOLTADA * _rng.randf_range(0.4, 1.0)
	_gemas.append(g)

func _process(delta: float) -> void:
	if _tiempo_cadena > 0.0:
		_tiempo_cadena -= delta
		if _tiempo_cadena <= 0.0:
			_cadena = 0 # el encadenado se rompe si pasan demasiado tiempo
	if _jugador == null or not is_instance_valid(_jugador):
		return
	# El radio de imán lo amplía el pasivo SSD (iman_mult del jugador).
	var iman = _jugador.get("iman_mult")
	var radio_iman := RADIO_IMAN_BASE * (float(iman) if iman != null else 1.0)
	var objetivo := _jugador.global_position
	for i in range(_gemas.size() - 1, -1, -1):
		var g: Node2D = _gemas[i]
		var hacia := objetivo - g.global_position
		var d := hacia.length()
		if d <= RADIO_RECOGIDA:
			_recoger(g, i)
		elif d <= radio_iman:
			# Imán: acelera cuanto más cerca está la gema.
			var paso := VEL_IMAN * delta * (1.0 + (radio_iman - d) / radio_iman)
			g.global_position += hacia / d * paso
			_velocidades.erase(g)
		else:
			var v: Vector2 = _velocidades.get(g, Vector2.ZERO)
			g.global_position += v * delta
			v *= 0.9 # fricción de la suelta
			if v.length_squared() < 4.0:
				_velocidades.erase(g)
			else:
				_velocidades[g] = v

func _recoger(g: Node2D, indice: int) -> void:
	_gemas.remove_at(indice)
	_velocidades.erase(g)
	g.hide()
	_libres.append(g)
	_cadena += 1
	_tiempo_cadena = CADENA_VENTANA
	# El tono del sfx sube con la cadena (se limita para no chillar).
	var tono := minf(1.0 + (_cadena - 1) * TONO_PASO, TONO_MAX)
	AudioManager.play_sfx("byte", 2, 0.02, 0.0, tono)
	GameState.ganar_xp(1) # la curva de XP y level_up viven en GameState