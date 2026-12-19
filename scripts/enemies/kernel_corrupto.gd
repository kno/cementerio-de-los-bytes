extends EnemyBase
## Kernel Corrupto: jefe final (T6, S2). Vida alta, fases de ataque por % de
## vida y muerte con secuencia propia.
##
## Para la barra de jefe (T7):
##   vida_max / vida       -> vida actual y máxima (heredadas de EnemyBase)
##   fraccion_vida()       -> vida / vida_max (0..1)
##   fase                  -> 1..3 (según umbrales de vida)
##   señal vida_cambiada(vida, vida_max)
##   señal fase_cambiada(fase_nueva)
##   señal jefe_muerto(posicion)  -> al terminar la secuencia de muerte
##
## Fases (por fracción de vida restante):
##   1 (> UMBRAL_FASE2): ráfagas de proyectiles teledirigidos.
##   2..3: se suman oleadas radiales y embestidas (telegrafía + carga).
##   3 (<= UMBRAL_FASE3): furia, todo más rápido.
## Los proyectiles salen del pool interno PoolProyectiles (sin instantiate en
## caliente). La muerte es una secuencia de explosiones escalonadas.

signal vida_cambiada(vida: float, vida_max: float)
signal fase_cambiada(fase_nueva: int)
signal jefe_muerto(posicion: Vector2)

enum Embestida { NINGUNA, TELEGRAFIA, CARGA }

const VIDA_JEFE := 1500.0
const UMBRAL_FASE2 := 0.6 # <= 60 % de vida -> fase 2
const UMBRAL_FASE3 := 0.3 # <= 30 % de vida -> fase 3 (furia)
const DURACION_MUERTE_JEFE := 2.2
const INTERVALO_RAFAGA := 1.5
const INTERVALO_OLEADA := 2.4
const INTERVALO_EMBESTIDA := 4.5
const DURACION_TELEGRAFIA := 0.5
const DURACION_CARGA := 0.7
const MULT_CARGA := 3.2
const DANO_PROYECTIL := 12.0
const VELOCIDAD_PROYECTIL := 85.0
const GIRO_MAXIMO := 2.6 # rad/s de los teledirigidos
const INTERVALO_EXPLOSION := 0.35

var fase := 1
## Pool interno de proyectiles ( nodo PoolProyectiles de la escena).
var _pool_proyectiles: PoolNodos
var _temporizador_rafaga := 0.0
var _temporizador_oleada := 0.0
var _temporizador_embestida := 0.0
var _estado_embestida := Embestida.NINGUNA
var _t_embestida := 0.0
var _dir_embestida := Vector2.RIGHT
var _temporizador_explosion := 0.0

func _init() -> void:
	tipo = "kernel_corrupto"
	nombre_clave = "JEFE_KERNEL_CORRUPTO"
	id_sprites = "kernel_corrupto"
	sfx_muerte = "rugido_jefe"
	sfx_muerte_prioridad = 5

func reset(pos: Vector2, stats: Dictionary) -> void:
	var s := stats.duplicate()
	if not s.has("vida"):
		s["vida"] = VIDA_JEFE
	super.reset(pos, s)
	duracion_muerte = DURACION_MUERTE_JEFE
	fase = 1
	_temporizador_rafaga = 1.0
	_temporizador_oleada = 1.6
	_temporizador_embestida = 2.5
	_estado_embestida = Embestida.NINGUNA
	_t_embestida = 0.0
	_temporizador_explosion = 0.0
	_pool_proyectiles = get_node_or_null("PoolProyectiles")
	vida_cambiada.emit(vida, vida_max)

## Fracción de vida restante (0..1); la usa la barra de jefe de T7.
func fraccion_vida() -> float:
	return vida / vida_max if vida_max > 0.0 else 0.0

func recibir_dano(cantidad: float, critico := false) -> bool:
	var murio := super.recibir_dano(cantidad, critico)
	if murio:
		return true
	vida_cambiada.emit(vida, vida_max)
	# Transición de fase por % de vida (solo hacia peor).
	var fraccion := fraccion_vida()
	var fase_nueva := 1
	if fraccion <= UMBRAL_FASE3:
		fase_nueva = 3
	elif fraccion <= UMBRAL_FASE2:
		fase_nueva = 2
	if fase_nueva != fase:
		fase = fase_nueva
		fase_cambiada.emit(fase)
		AudioManager.play_sfx("rugido_jefe", 5)
	return false

func _actuar(delta: float) -> void:
	_temporizador_rafaga -= delta
	_temporizador_oleada -= delta
	_temporizador_embestida -= delta
	match fase:
		1: # ráfagas de proyectiles teledirigidos
			if _temporizador_rafaga <= 0.0:
				_temporizador_rafaga = INTERVALO_RAFAGA
				_disparar(3, false)
		2: # oleadas radiales + embestidas
			if _temporizador_rafaga <= 0.0:
				_temporizador_rafaga = INTERVALO_RAFAGA * 0.85
				_disparar(8, true)
			if _temporizador_embestida <= 0.0:
				_temporizador_embestida = INTERVALO_EMBESTIDA
				_iniciar_embestida()
		3: # furia: ráfagas + oleadas + embestidas, todo más rápido
			if _temporizador_rafaga <= 0.0:
				_temporizador_rafaga = INTERVALO_RAFAGA * 0.6
				_disparar(4, false)
			if _temporizador_oleada <= 0.0:
				_temporizador_oleada = INTERVALO_OLEADA * 0.6
				_disparar(10, true)
			if _temporizador_embestida <= 0.0:
				_temporizador_embestida = INTERVALO_EMBESTIDA * 0.7
				_iniciar_embestida()

func _iniciar_embestida() -> void:
	_estado_embestida = Embestida.TELEGRAFIA
	_t_embestida = DURACION_TELEGRAFIA
	AudioManager.play_sfx("disparo_jefe", 4)

func _mover(_delta: float) -> void:
	if _estado_embestida == Embestida.NINGUNA:
		super._mover(_delta) # persecución lenta
		return
	if _estado_embestida == Embestida.TELEGRAFIA:
		_t_embestida -= _delta
		_sprite.modulate = Color(1.0, 0.5, 0.5) # aviso de embestida
		if _t_embestida <= 0.0:
			_estado_embestida = Embestida.CARGA
			_t_embestida = DURACION_CARGA
			_dir_embestida = _direccion_hacia_jugador()
	else: # CARGA
		_t_embestida -= _delta
		global_position += _dir_embestida * velocidad * MULT_CARGA * _delta
		if _t_embestida <= 0.0:
			_estado_embestida = Embestida.NINGUNA
			_sprite.modulate = Color.WHITE
	if _grid != null:
		_grid.mover(self)

func _direccion_hacia_jugador() -> Vector2:
	if _jugador != null and is_instance_valid(_jugador):
		var d := _jugador.global_position - global_position
		if d.length_squared() > 0.0001:
			return d.normalized()
	return Vector2.RIGHT

## Dispara proyectiles desde el pool interno. `radial`: oleada en círculo
## (vuelo recto); si no, ráfaga teledirigida hacia el jugador.
func _disparar(cantidad: int, radial: bool) -> void:
	if _pool_proyectiles == null:
		return
	var base_dir := _direccion_hacia_jugador()
	for i in cantidad:
		var p = _pool_proyectiles.pedir()
		if p == null:
			return # pool agotado: sin instantiate en caliente
		var dir: Vector2
		if radial:
			dir = Vector2.from_angle(TAU * float(i) / float(cantidad))
		else:
			dir = base_dir.rotated(_rng.randf_range(-0.35, 0.35))
		p.call("iniciar", global_position, dir, _jugador, DANO_PROYECTIL,
				VELOCIDAD_PROYECTIL, 0.0 if radial else GIRO_MAXIMO, _pool_proyectiles)
	AudioManager.play_sfx("disparo_jefe", 3)

# --- Muerte con secuencia: explosiones escalonadas + señal jefe_muerto --------

func _morir_extra() -> void:
	_audio_rugido()
	_temporizador_explosion = 0.1

func _durante_muerte(delta: float) -> void:
	_temporizador_explosion -= delta
	if _temporizador_explosion <= 0.0:
		_temporizador_explosion = INTERVALO_EXPLOSION
		# Explosión escalonada: ráfaga de partículas con offset aleatorio.
		_particulas.position = Vector2(_rng.randf_range(-9.0, 9.0), _rng.randf_range(-9.0, 9.0))
		_particulas.amount = 30
		_particulas.initial_velocity_max = 95.0
		_particulas.restart()
		AudioManager.play_sfx("explosion_troyano", 5)
		AudioManager.play_sfx("impacto", 4)
		AudioManager.duck(-6.0, 0.05, 0.2, 0.3)

func _muerte_completada() -> void:
	_particulas.position = Vector2.ZERO
	jefe_muerto.emit(global_position)

func _audio_rugido() -> void:
	AudioManager.play_sfx("rugido_jefe", 6)
	AudioManager.duck(-8.0, 0.1, 0.5, 0.6)