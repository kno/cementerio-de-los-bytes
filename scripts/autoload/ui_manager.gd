extends CanvasLayer
## Transiciones de pantalla, zonas seguras y vibración.

signal safe_area_changed(margenes: Dictionary)
signal transition_finished

enum Transicion { FADE, GLITCH }

var _overlay: ColorRect
var _tween: Tween

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_overlay = ColorRect.new()
	_overlay.color = GameState.PALETTE.fondo
	_overlay.modulate.a = 0.0
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)
	get_tree().root.size_changed.connect(func(): safe_area_changed.emit(get_safe_margins()))

## Cambia de escena con transición: cubre la pantalla, cambia y descubre.
func change_scene(ruta: String, tipo: Transicion = Transicion.FADE, duracion := 0.4) -> void:
	await _cubrir(tipo, duracion * 0.5)
	get_tree().change_scene_to_file(ruta)
	await get_tree().process_frame
	await _descubrir(tipo, duracion * 0.5)
	transition_finished.emit()

func _cubrir(tipo: Transicion, dur: float) -> void:
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP # bloquea input durante la transición
	_nuevo_tween()
	if tipo == Transicion.GLITCH:
		_tween.tween_method(_glitch, 0.0, 1.0, dur)
	else:
		_tween.tween_property(_overlay, "modulate:a", 1.0, dur)
	await _tween.finished

func _descubrir(tipo: Transicion, dur: float) -> void:
	_nuevo_tween()
	if tipo == Transicion.GLITCH:
		_tween.tween_method(_glitch, 1.0, 0.0, dur)
	else:
		_tween.tween_property(_overlay, "modulate:a", 0.0, dur)
	await _tween.finished
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _nuevo_tween() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()

## Efecto glitch: parpadeo de colores de la paleta con opacidad creciente.
func _glitch(t: float) -> void:
	var p: Palette = GameState.PALETTE
	var cols := [p.magenta, p.cian, p.fondo, p.verde]
	_overlay.color = cols[randi() % cols.size()] if t < 0.9 else p.fondo
	_overlay.modulate.a = t if randf() < 0.7 else minf(1.0, t + 0.3)

## Márgenes seguros (notch/barras) en píxeles del viewport lógico.
## Devuelve {left, top, right, bottom}; todo 0 si no hay recorte.
func get_safe_margins() -> Dictionary:
	var m := {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
	if not Platform.is_mobile():
		return m
	var area: Rect2i = DisplayServer.get_display_safe_area()
	var pantalla: Vector2i = DisplayServer.screen_get_size()
	var ventana: Vector2i = DisplayServer.window_get_size()
	if pantalla.x <= 0 or pantalla.y <= 0 or ventana.x <= 0:
		return m
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var ex := vp.x / float(ventana.x)
	var ey := vp.y / float(ventana.y)
	m["left"] = maxf(0.0, area.position.x) * ex
	m["top"] = maxf(0.0, area.position.y) * ey
	m["right"] = maxf(0.0, pantalla.x - area.end.x) * ex
	m["bottom"] = maxf(0.0, pantalla.y - area.end.y) * ey
	return m

## Aplica las zonas seguras a un MarginContainer (y las mantiene actualizadas).
## La conexión se retira al salir el árbol (las pantallas de T7 se crean y
## liberan varias veces por sesión; sin esto quedarían lambdas con capturas
## liberadas en la señal del autoload).
func apply_safe_area(contenedor: MarginContainer) -> void:
	var aplicar := func(m: Dictionary):
		if not is_instance_valid(contenedor):
			return
		contenedor.add_theme_constant_override("margin_left", int(ceil(m["left"])))
		contenedor.add_theme_constant_override("margin_top", int(ceil(m["top"])))
		contenedor.add_theme_constant_override("margin_right", int(ceil(m["right"])))
		contenedor.add_theme_constant_override("margin_bottom", int(ceil(m["bottom"])))
	if not safe_area_changed.is_connected(aplicar):
		safe_area_changed.connect(aplicar)
	if not contenedor.tree_exited.is_connected(_desconectar_safe_area.bind(aplicar)):
		contenedor.tree_exited.connect(_desconectar_safe_area.bind(aplicar))
	aplicar.call(get_safe_margins())

func _desconectar_safe_area(aplicar: Callable) -> void:
	if safe_area_changed.is_connected(aplicar):
		safe_area_changed.disconnect(aplicar)

## Vibración háptica: sólo en móvil y si el ajuste está activo.
func vibrate(ms := 40) -> void:
	if Platform.is_mobile() and SaveManager.get_setting("vibration", true):
		Input.vibrate_handheld(ms)
