extends CharacterBody2D
## SENTINEL.exe: personaje del jugador. Movimiento unificado (teclado, mando y
## joystick táctil flotante -> un único Vector2), daño por contacto con
## invulnerabilidad breve, flash/glitch al recibir daño (efecto desactivable
## con el ajuste "efectos_visual"). El disparo lo gestiona el Arsenal hijo
## (Fase 2): armas, pasivos y evoluciones; aquí sólo vida, movimiento y
## contacto, más el radio de imán que exponen las gemas (bytes.gd).

signal vida_cambiada(vida: float, vida_max: float)
signal jugador_muerto

const VELOCIDAD := 92.0
const VIDA_MAX := 100.0
const INVULNERABLE_D := 0.8
const RADIO_CONTACTO := 11.0
const DANO_CONTACTO := 10.0
const DURACION_FLASH := 0.3

var vida := VIDA_MAX
var vida_max := VIDA_MAX
## Multiplicador del radio de imán de gemas (lo fija el arsenal con SSD).
var iman_mult := 1.0
## Gancho de prueba usado por tools/check_project.gd para simular partidas.
var invulnerable := false

var _grid: SpatialGrid
var _arsenal: Arsenal
var _sprite: AnimatedSprite2D
var _invocacion := 0.0
var _flash := 0.0
var _efectos := true
var _estado_anim := ""
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	vida_max = VIDA_MAX
	vida = VIDA_MAX
	_efectos = bool(SaveManager.get_setting("efectos_visual", true))
	_sprite = $Sprite
	_sprite.sprite_frames = _construir_frames()
	_reproducir("idle")
	add_to_group("jugador")
	_arsenal = $Arsenal
	# La RAM extra (pasivo) aumenta la vida máxima; se cura el mismo delta.
	_arsenal.vida_ganada.connect(_vida_ganada)
	vida_cambiada.emit(vida, vida_max)

## Lo llama main.gd al configurar la partida.
func configurar(grid: SpatialGrid, proyectiles: PoolNodos, ondas: PoolNodos, chispas: PoolNodos) -> void:
	_grid = grid
	_arsenal.configurar(grid, proyectiles, ondas, chispas)

func _vida_ganada(cantidad: float) -> void:
	vida_max += cantidad
	vida = minf(vida + cantidad, vida_max)
	vida_cambiada.emit(vida, vida_max)

func _construir_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.add_animation("idle")
	sf.set_animation_loop("idle", true)
	sf.set_animation_speed("idle", 4.0)
	sf.add_animation("run")
	sf.set_animation_loop("run", true)
	sf.set_animation_speed("run", 10.0)
	sf.add_animation("hurt")
	sf.set_animation_loop("hurt", false)
	sf.set_animation_speed("hurt", 8.0)
	for i in 4:
		sf.add_frame("idle", load("res://assets/sprites/player_idle_%d.png" % i))
		sf.add_frame("run", load("res://assets/sprites/player_run_%d.png" % i))
		sf.add_frame("hurt", load("res://assets/sprites/player_hurt_%d.png" % i))
	return sf

func _physics_process(delta: float) -> void:
	if not GameState.jugando():
		return
	var dir := _direccion()
	velocity = dir * VELOCIDAD
	move_and_slide()
	_invocacion = maxf(0.0, _invocacion - delta)
	# Daño por contacto vía rejilla espacial (sin física).
	if _grid != null and _invocacion <= 0.0 and not invulnerable:
		if not _grid.consultar_circulo(global_position, RADIO_CONTACTO).is_empty():
			recibir_dano(DANO_CONTACTO)
	_animar(dir)

## Dirección unificada: acciones move_* (teclado y mando) + joystick táctil.
func _direccion() -> Vector2:
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var joystick := get_tree().get_first_node_in_group("joystick_tactil")
	if joystick != null:
		dir += joystick.direccion
	return dir.limit_length(1.0)

func _animar(dir: Vector2) -> void:
	var frames := _sprite.sprite_frames
	var estado := "idle"
	if _sprite.animation == "hurt" and frames != null \
			and _sprite.frame < frames.get_frame_count("hurt") - 1:
		estado = "hurt" # aún se está reproduciendo la animación de daño
	elif dir.length_squared() > 0.01:
		estado = "run"
	if estado != _estado_anim:
		_reproducir(estado)

func _reproducir(estado: String) -> void:
	_estado_anim = estado
	_sprite.play(estado)

func _process(delta: float) -> void:
	# Flash/glitch al recibir daño (efecto simple desactivable).
	if _flash > 0.0:
		_flash -= delta
		if _efectos:
			_sprite.modulate.a = 0.35 if fmod(_flash, 0.08) < 0.04 else 1.0
			_sprite.position = Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0))
		else:
			_sprite.modulate.a = 1.0
			_sprite.position = Vector2.ZERO
	else:
		_sprite.modulate.a = 1.0
		_sprite.position = Vector2.ZERO

## Cura (objeto Backup, T8/S4): restaura vida hasta el máximo y notifica.
func curar(cantidad: float) -> void:
	if vida <= 0.0:
		return
	vida = minf(vida_max, vida + cantidad)
	vida_cambiada.emit(vida, vida_max)

func recibir_dano(cantidad: float) -> void:
	if invulnerable or _invocacion > 0.0 or vida <= 0.0:
		return
	vida = maxf(0.0, vida - cantidad)
	vida_cambiada.emit(vida, vida_max)
	_invocacion = INVULNERABLE_D
	_flash = DURACION_FLASH
	AudioManager.play_sfx("dano", 4)
	UIManager.vibrate(60)
	_reproducir("hurt")
	_mostrar_numero(global_position + Vector2.UP * 8.0, str(int(round(cantidad))), "normal")
	if vida <= 0.0:
		set_physics_process(false)
		jugador_muerto.emit()

func _mostrar_numero(pos_mundo: Vector2, texto: String, tipo: String) -> void:
	var numeros := get_tree().get_first_node_in_group("numeros")
	if numeros != null:
		numeros.mostrar(pos_mundo, texto, tipo)