class_name PantallazoAzul
extends EventoBase
## Pantallazo azul (T8, S3): pantalla azul breve con glitch y efecto
## mecánico — todos los enemigos activos se congelan 2 s y el spawn se
## reduce a la mitad mientras el evento está activo. Ambos efectos son
## reversibles (el aturdimiento expira solo; modificador_spawn vuelve a 1.0
## al finalizar). La parte visual respeta el ajuste existente "efectos_visual"
## (el efecto mecánico se mantiene siempre).

const DURACION_CONGELACION := 2.0 # segundos que se congelan los enemigos
const DURACION_GLITCH := 0.6 # parpadeo/jitter de la pantalla azul
const MULT_SPAWN := 2.0 # intervalo de spawn x2 mientras esté activo
const ALFA_AZUL := 0.55

var _pool: PoolsEnemigos
var _overlay: CanvasLayer
var _rect: ColorRect
var _glitch_t := 0.0
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	duracion = 5.0
	clave = "pantallazo_azul"

## Recibe el pool de enemigos (para congelarlos); null tolerado (el API
## check lo instancia sin dependencias).
func configurar(pool: PoolsEnemigos) -> void:
	_pool = pool

func _al_iniciar() -> void:
	_rng.randomize() # sólo variación visual (no afecta la determinidad de la partida)
	# Efecto mecánico: congela todos los enemigos activos (reversible: el
	# aturdimiento de EnemyBase expira solo).
	if _pool != null:
		for e in _pool.enemigos_activos():
			if e.has_method("aturdir"):
				e.call("aturdir", DURACION_CONGELACION)
	modificador_spawn = MULT_SPAWN
	# Efecto visual (desactivable vía el ajuste existente "efectos_visual").
	if bool(SaveManager.get_setting("efectos_visual", true)):
		_construir_overlay()

func _al_procesar(delta: float) -> void:
	if _rect == null or not _rect.visible:
		return
	_glitch_t -= delta
	if _glitch_t > 0.0:
		# Glitch: parpadeo de alfa y jitter aleatorio de la pantalla azul.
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

## Pantalla azul a pantalla completa (capa propia por encima del HUD).
func _construir_overlay() -> void:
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