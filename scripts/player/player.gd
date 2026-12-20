extends CharacterBody2D
## SENTINEL.exe: personaje del player. Movimiento unificado (teclado, mando y
## joystick táctil flotante -> un único Vector2), daño por contacto con
## invulnerabilidad breve, flash/glitch al receive daño (efecto desactivable
## con el ajuste "efectos_visual"). El disparo lo gestiona el Arsenal hijo
## (Fase 2): weapons, passives y evoluciones; aquí sólo health, movimiento y
## contacto, más el radius de imán que exponen las gems (bytes.gd).

signal health_changed(health: float, max_health: float)
signal player_muerto

const VELOCIDAD := 92.0
const HEALTH_MAX := 100.0
const INVULNERABLE_D := 0.8
const RADIO_CONTACTO := 11.0
const DANO_CONTACTO := 10.0
const DURACION_FLASH := 0.3

var health := HEALTH_MAX
var max_health := HEALTH_MAX
## Multiplicador del radius de imán de gems (lo fija el arsenal con SSD).
var magnet_mult := 1.0
var speed_mult := 1.0
## Gancho de prueba usado por tools/check_project.gd para simular runs.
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
	_aplicar_tienda()
	_rng.randomize()
	max_health = HEALTH_MAX
	health = HEALTH_MAX
	_efectos = bool(SaveManager.get_setting("efectos_visual", true))
	_sprite = $Sprite
	_sprite.sprite_frames = _build_frames()
	_reproducir("idle")
	add_to_group("player")
	_arsenal = $Arsenal
	# La RAM extra (passive) aumenta la health máxima; se cura el mismo delta.
	_arsenal.health_ganada.connect(_health_ganada)
	health_changed.emit(health, max_health)

## Lo llama main.gd al configurar la run.
func configurar(grid: SpatialGrid, projectiles: NodePool, waves: NodePool, sparks: NodePool) -> void:
	_grid = grid
	_arsenal.configurar(grid, projectiles, waves, sparks)

func _health_ganada(cantidad: float) -> void:
	max_health += cantidad
	health = minf(health + cantidad, max_health)
	health_changed.emit(health, max_health)

func _build_frames() -> SpriteFrames:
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
	velocity = dir * VELOCIDAD * speed_mult
	move_and_slide()
	_invocacion = maxf(0.0, _invocacion - delta)
	# Daño por contacto vía rejilla espacial (sin física).
	if _grid != null and _invocacion <= 0.0 and not invulnerable:
		if not _grid.consultar_circulo(global_position, RADIO_CONTACTO).is_empty():
			receive_dano(DANO_CONTACTO)
	_animar(dir)

## Dirección unificada: acciones move_* (teclado y mando) + joystick táctil.
func _direccion() -> Vector2:
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var joystick := get_tree().get_first_node_in_group("touch_joystick")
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
	# Flash/glitch al receive daño (efecto simple desactivable).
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

## Cura (item Backup, T8/S4): restaura health hasta el máximo y notifica.
func curar(cantidad: float) -> void:
	if health <= 0.0:
		return
	health = minf(max_health, health + cantidad)
	health_changed.emit(health, max_health)

func receive_dano(cantidad: float) -> void:
	if invulnerable or _invocacion > 0.0 or health <= 0.0:
		return
	health = maxf(0.0, health - cantidad)
	health_changed.emit(health, max_health)
	_invocacion = INVULNERABLE_D
	_flash = DURACION_FLASH
	AudioManager.play_sfx("dano", 4)
	UIManager.vibrate(60)
	_reproducir("hurt")
	_show_numero(global_position + Vector2.UP * 8.0, str(int(round(cantidad))), "normal")
	if health <= 0.0:
		set_physics_process(false)
		player_muerto.emit()

func _show_numero(pos_world: Vector2, text: String, type: String) -> void:
	var numeros := get_tree().get_first_node_in_group("numeros")
	if numeros != null:
		numeros.display(pos_world, text, type)

## Phase 4 T16: applies the permanent upgrades bought in the shop
## (vida -> max_health, iman -> magnet_mult, velocidad -> speed_mult).
func _aplicar_tienda() -> void:
	var sm = get_node_or_null("/root/SaveManager")
	if sm == null:
		return
	var lv_vida: int = sm.get_shop_level("vida")
	max_health = HEALTH_MAX + 10.0 * float(lv_vida)
	health = max_health
	magnet_mult += 0.15 * float(sm.get_shop_level("iman"))
	speed_mult += 0.05 * float(sm.get_shop_level("velocidad"))
	# Phase 4 T17: multipliers and tint of the selected character.
	var ch = CharacterDataLoader.load_character(str(sm.get_character()))
	if ch != null:
		max_health *= float(ch.vida_mult)
		health = max_health
		speed_mult *= float(ch.velocidad_mult)
		magnet_mult *= float(ch.magnet_mult)
		if _sprite != null:
			_sprite.modulate = Color(ch.tinte)
