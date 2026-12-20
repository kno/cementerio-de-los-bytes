class_name BlueScreen
extends EventBase
## Blue screen (T8, S3): brief blue screen with glitch and a
## mechanical effect — all active enemies freeze 2 s and spawn is
## halved while the event is active. Both effects are
## reversible (the stun expires by itself; modificador_spawn returns to 1.0
## on finish). The visual part respects the existing "efectos_visual"
## setting (the mechanical effect always applies).

const DURACION_CONGELACION := 2.0 # segundos que se congelan los enemies
const DURACION_GLITCH := 0.6 # parpadeo/jitter de la pantalla azul
const MULT_SPAWN := 2.0 # intervalo de spawn x2 mientras esté active
const ALFA_AZUL := 0.55

var _pool: EnemyPools
var _overlay: CanvasLayer
var _rect: ColorRect
var _glitch_t := 0.0
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	duracion = 5.0
	clave = "pantallazo_azul"

## Receives the enemy pool (to freeze them); null tolerated (the API
## check instantiates it without dependencies).
func configurar(pool: EnemyPools) -> void:
	_pool = pool

func _al_iniciar() -> void:
	_rng.randomize() # sólo variación visual (no afecta la determinidad de la run)
	# Mechanical effect: freezes all active enemies (reversible: EnemyBase's
	# stun expires by itself).
	if _pool != null:
		for e in _pool.enemies_active():
			if e.has_method("aturdir"):
				e.call("aturdir", DURACION_CONGELACION)
	modificador_spawn = MULT_SPAWN
	# Visual effect (disableable via the existing "efectos_visual" setting).
	if bool(SaveManager.get_setting("efectos_visual", true)):
		_build_overlay()

func _al_procesar(delta: float) -> void:
	if _rect == null or not _rect.visible:
		return
	_glitch_t -= delta
	if _glitch_t > 0.0:
		# Glitch: alpha flicker and random jitter of the blue screen.
		_rect.color.a = ALFA_AZUL * (0.55 + _rng.randf() * 0.45)
		_rect.position = Vector2(_rng.randf_range(-3.0, 3.0), _rng.randf_range(-2.0, 2.0))
	else:
		_rect.visible = false # la pantalla vuelve a la normalidad

func _al_finalizar() -> void:
	modificador_spawn = 1.0
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null
		_rect = null

## Full-screen blue screen (own layer above the HUD).
func _build_overlay() -> void:
	var palette: Palette = GameState.PALETTE
	_overlay = CanvasLayer.new()
	_overlay.layer = 20 # por encima del HUD (capa por defecto 1)
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.color = Color(palette.cian_oscuro, ALFA_AZUL)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_rect)
	add_child(_overlay)
	_glitch_t = DURACION_GLITCH