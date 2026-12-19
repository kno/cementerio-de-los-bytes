class_name EnemyBase
extends Node2D
## Base común de todos los enemigos (T6, Fase 3). Extrae del Gusano lo común:
## vida, velocidad, daño por contacto (vía rejilla espacial), animación walk y
## muerte con desintegración, registro en el grupo "mundo" y soporte de flags
## de élite (minibosses de T7).
##
## Lo gestiona un pool (PoolNodos): nunca se instancia ni libera en caliente.
## Interfaz de pool / API común para el spawner (T7):
##   reset(pos, stats)  -> configura la instancia y la activa (ACTIVO)
##   morir()            -> fuerza la muerte (secuencia de desintegración)
##   esta_muerto()      -> true si la instancia está muriendo o ya murió
##   recibir_dano(cantidad, critico) -> bool (true si esta vez murió)
##   aturdir(duracion)  -> el enemigo no se mueve ese tiempo (Pulso EMP)
##   sembrar(semilla)   -> semilla determinista (grupo "mundo")
##   iniciar(...)       -> forma legacy (la usa el spawner de la Fase 1)
##
## Claves de `stats` (Dictionary de reset):
##   "vida" (float), "velocidad" (float), "dano_contacto" (float),
##   "grid" (SpatialGrid), "jugador" (Node2D), "pool" (PoolNodos, opcional),
##   "elite" (bool, opcional: vida xELITE_VIDA_MULT, daño xELITE_DANO_MULT,
##            escala ELITE_ESCALA y brillo).
##
## Señal: muerta(tipo, posicion, es_elite) — se emite al morir.
## Hooks para subclasses: _actuar(delta), _mover(delta), _morir_extra(),
## _durante_muerte(delta), _muerte_completada().

signal muerta(tipo: String, posicion: Vector2, es_elite: bool)

enum Estado { LIBRE, ACTIVO, MRIENDO }

const RADIO_SEPARACION := 10.0
const MAX_VECINOS := 6
## Flags de élite (minibosses por etapa, T7/S2): vida x8, daño x1.5,
## escala 1.5x y brillo. Se activan con stats["elite"] o aplicar_elite().
const ELITE_VIDA_MULT := 8.0
const ELITE_DANO_MULT := 1.5
const ELITE_ESCALA := 1.5

## Identidad (la fija cada subclass en _init).
var tipo := "enemigo"
## Clave tr() del nombre (es/en); la usan el HUD y los rótulos de T7.
var nombre_clave := ""
## Prefijo de los sprites: assets/sprites/<id_sprites>_{walk,death}_<n>.png.
var id_sprites := "gusano"
## Estadísticas por defecto del tipo (las lee el spawner de T7).
var vida := 20.0
var vida_max := 20.0
var velocidad := 40.0
var dano_contacto := 10.0
var estado := Estado.LIBRE
var es_elite := false
## Duración de la secuencia de muerte (el jefe la alarga).
var duracion_muerte := 0.45
## Sfx de muerte (nombre sin sufijo _<n>; el AudioManager elige variante).
var sfx_muerte := "muerte"
var sfx_muerte_prioridad := 2
## Color de las partículas de desintegración.
var color_particulas := Color.WHITE

var _sprite: AnimatedSprite2D
var _particulas: CPUParticles2D
var _grid: SpatialGrid
var _jugador: Node2D
var _pool: PoolNodos
var _temporizador_muerte := 0.0
var _aturdir := 0.0 # segundos restantes de aturdimiento (Pulso EMP)
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	add_to_group("mundo")
	_rng.randomize() # valor por defecto; la partida lo siembra con sembrar()
	_sprite = $Sprite
	_sprite.sprite_frames = _construir_frames()
	_particulas = _construir_particulas()
	add_child(_particulas)
	estado = Estado.LIBRE
	set_process(false) # el pool (o reset) lo activa al pedir el nodo

## Frames walk/death desde assets/sprites/<id_sprites>_<anim>_<n>.png.
func _construir_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.add_animation("walk")
	sf.set_animation_loop("walk", true)
	sf.set_animation_speed("walk", 8.0)
	sf.add_animation("death")
	sf.set_animation_loop("death", false)
	sf.set_animation_speed("death", 12.0)
	for i in 4:
		sf.add_frame("walk", load("res://assets/sprites/%s_walk_%d.png" % [id_sprites, i]))
		sf.add_frame("death", load("res://assets/sprites/%s_death_%d.png" % [id_sprites, i]))
	return sf

## Desintegración en píxeles: ráfaga de partículas del color del enemigo.
func _construir_particulas() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	var palette: Palette = GameState.PALETTE
	p.amount = 22
	p.lifetime = 0.5
	p.one_shot = true
	p.explosiveness = 1.0
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 25.0
	p.initial_velocity_max = 70.0
	p.scale_amount_min = 0.4
	p.scale_amount_max = 0.9
	p.color = color_particulas if color_particulas != Color.WHITE else palette.magenta
	p.emitting = false
	return p

## Lo llama GameState.nueva_partida (grupo "mundo") con la semilla de la
## partida. Cada instancia del pool tiene su propio rng: con la misma semilla
## la secuencia de variaciones por nodo es determinista.
func sembrar(semilla: int) -> void:
	_rng.seed = semilla + 202

## API común de pool: configura y activa la instancia (ver claves arriba).
func reset(pos: Vector2, stats: Dictionary) -> void:
	global_position = pos
	vida = float(stats.get("vida", 20.0))
	velocidad = float(stats.get("velocidad", 40.0)) * _rng.randf_range(0.85, 1.15)
	dano_contacto = float(stats.get("dano_contacto", 10.0))
	_grid = stats.get("grid")
	_jugador = stats.get("jugador")
	_pool = stats.get("pool")
	es_elite = bool(stats.get("elite", false))
	if es_elite:
		vida *= ELITE_VIDA_MULT
		dano_contacto *= ELITE_DANO_MULT
	vida_max = vida
	_aplicar_visual_elite()
	_sprite.modulate = Color.WHITE
	_sprite.self_modulate = Color.WHITE
	estado = Estado.ACTIVO
	_sprite.play("walk")
	_aturdir = 0.0
	show()
	set_process(true)
	if _grid != null:
		_grid.registrar(self)

## Forma legacy de reset (la llama el spawner de la Fase 1/2 con positional).
func iniciar(pos: Vector2, vida_inicial: float, velocidad_inicial: float, dano: float,
		grid: SpatialGrid, jugador: Node2D, pool: PoolNodos) -> void:
	reset(pos, {
		"vida": vida_inicial, "velocidad": velocidad_inicial, "dano_contacto": dano,
		"grid": grid, "jugador": jugador, "pool": pool,
	})

## Convierte la instancia en élite (miniboss) tras el reset: vida x8,
## daño x1.5, escala 1.5x y brillo. Idempotente.
func aplicar_elite() -> void:
	if es_elite:
		return
	es_elite = true
	vida *= ELITE_VIDA_MULT
	vida_max = vida
	dano_contacto *= ELITE_DANO_MULT
	_aplicar_visual_elite()

func _aplicar_visual_elite() -> void:
	scale = Vector2(ELITE_ESCALA, ELITE_ESCALA) if es_elite else Vector2.ONE
	# Brillo: self_modulate (independiente del tinte de muerte/aturdimiento).
	if _sprite != null:
		_sprite.self_modulate = Color(1.45, 1.35, 1.0) if es_elite else Color.WHITE

## Lo llama la onda del Pulso EMP: el enemigo no se mueve este tiempo.
func aturdir(duracion: float) -> void:
	if estado != Estado.ACTIVO:
		return
	_aturdir = maxf(_aturdir, duracion)
	# Tinte "congelado" preservando el alfa: el fantasma del Popup (oculto,
	# bugfix playtest2 S2) sigue semitransparente mientras dura el aturdimiento.
	_sprite.modulate = Color(0.6, 0.9, 1.0, _sprite.modulate.a)

func _process(delta: float) -> void:
	match estado:
		Estado.ACTIVO:
			if not GameState.jugando():
				return # congelado al terminar la partida
			if _aturdir > 0.0:
				_aturdir -= delta
				if _aturdir <= 0.0:
					# Restaurar el tinte conservando el alfa (fantasma del Popup).
					_sprite.modulate = Color(1.0, 1.0, 1.0, _sprite.modulate.a)
				return # aturdido: no se mueve
			_actuar(delta)
			_mover(delta)
		Estado.MRIENDO:
			_temporizador_muerte -= delta
			_durante_muerte(delta)
			if _temporizador_muerte <= 0.0:
				estado = Estado.LIBRE
				_muerte_completada()
				if _pool != null:
					_pool.devolver(self)

## Movimiento por persecución del jugador + separación de vecinos (rejilla).
func _mover(delta: float) -> void:
	var dir := _direccion_persecucion()
	if dir.length_squared() > 1.0:
		dir = dir.normalized()
	global_position += dir * velocidad * delta
	_sprite.flip_h = dir.x < 0.0
	if _grid != null:
		_grid.mover(self)

## Dirección hacia el jugador con separación de enemigos vecinos.
func _direccion_persecucion() -> Vector2:
	var dir := Vector2.ZERO
	if _jugador != null and is_instance_valid(_jugador):
		dir = _jugador.global_position - global_position
		if dir.length_squared() > 0.0001:
			dir = dir.normalized()
	if _grid != null:
		var cerca: Array[Node2D] = _grid.consultar_circulo(global_position, RADIO_SEPARACION)
		var usados := 0
		for o in cerca:
			if o == self:
				continue
			var alejese := global_position - o.global_position
			if alejese.length_squared() > 0.0001:
				dir += alejese.normalized() * 0.7
			usados += 1
			if usados >= MAX_VECINOS:
				break
	return dir

## Aplica daño; devuelve true si esta vez murió.
func recibir_dano(cantidad: float, _critico := false) -> bool:
	if estado != Estado.ACTIVO:
		return false
	vida -= cantidad
	if vida > 0.0:
		return false
	morir()
	return true

## Fuerza la muerte: secuencia de desintegración + señales y efectos comunes.
func morir() -> void:
	if estado != Estado.ACTIVO:
		return
	estado = Estado.MRIENDO
	_temporizador_muerte = duracion_muerte
	if _grid != null:
		_grid.quitar(self)
	_sprite.play("death")
	_sprite.modulate = Color(1.0, 0.55, 0.55) # tinte glitch durante la muerte
	_particulas.restart() # desintegración en píxeles
	AudioManager.play_sfx(sfx_muerte, sfx_muerte_prioridad)
	GameState.registrar_baja()
	get_tree().call_group("gemas", "soltar", global_position)
	_morir_extra()
	muerta.emit(tipo, global_position, es_elite)

## true si la instancia está muriendo o ya murió (vida <= 0).
func esta_muerto() -> bool:
	return estado == Estado.MRIENDO or vida <= 0.0

# --- Hooks para subclasses (T6: popup, ransomware, jefe...) -------------------

## Extra por frame en estado ACTIVO (fases, ciclos de aparición, timers).
func _actuar(_delta: float) -> void:
	pass

## Extra al morir (explosiones, señales de bonus...). Se llama dentro de morir().
func _morir_extra() -> void:
	pass

## Extra por frame durante la muerte (secuencias escalonadas del jefe).
func _durante_muerte(_delta: float) -> void:
	pass

## Cuando termina la secuencia de muerte (antes de volver al pool).
func _muerte_completada() -> void:
	pass