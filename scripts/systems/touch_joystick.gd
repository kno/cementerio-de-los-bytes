extends Control
## Joystick táctil FLOTANTE: sólo aparece en pantallas táctiles. Surge donde
## se toca, se arrastra (dirección analógica en `direccion`) y desaparece al
## soltar. El node visual siempre ocupa >= 48 px en escala de pantalla.

var direccion := Vector2.ZERO

var _active := false
var _index := -1
var _origin := Vector2.ZERO
var _stick := Vector2.ZERO
var _radius := 24.0
## Arrastre de ratón como joystick de prueba en web de escritorio: índice
## interno separado del táctil real (sólo en export Web, Platform.is_web()).
var _activo_ratón := false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radius = _compute_radius()
	# player.gd busca el stick por este grupo: sin él la dirección no llega
	# al player (bugfix táctil web T9/S1).
	add_to_group("touch_joystick")

## >= 48 px en escala de pantalla: radius lógico = 48 / escala de pantalla
## (con la escala real el node nunca queda por debajo de 48 px físicos).
func _compute_radius() -> float:
	var escala := 1.0
	var vp := get_viewport()
	if vp != null and vp.content_scale_factor > 0.01:
		escala = vp.content_scale_factor
	return clampf(48.0 / escala, 12.0, 48.0)

## Convierte una posición de event (espacio de ventana: el espacio de
## InputEvent.position) al espacio del canvas donde dibuja _draw():
## get_canvas_transform() mapea canvas -> ventana, así que su inversa afín
## lleva ventana -> canvas. Hace falta con stretch canvas_items + escala
## entera + centrado (web móvil): ventana ≠ viewport y, sin esta conversión,
## la base del joystick aparece desplazada del dedo, con un error que crece
## con la distancia al origin. Estática y con firma testeable para el
## unitario con transformaciones sintéticas (tools/check_project.gd T12a).
static func ventana_a_canvas(pos_ventana: Vector2, canvas_transform: Transform2D) -> Vector2:
	return canvas_transform.affine_inverse() * pos_ventana

## Helper único de las tres paths de entrada (táctil abajo, arrastre y ratón
## web): posición del event -> espacio de dibujo de _draw(). Sin viewport
## (node fuera del árbol) la posición se devuelve tal cual.
func _pos_en_canvas(pos_ventana: Vector2) -> Vector2:
	var vp := get_viewport()
	if vp == null:
		return pos_ventana
	return ventana_a_canvas(pos_ventana, vp.get_canvas_transform())

func _input(event: InputEvent) -> void:
	# Sólo durante la run (el gate jugando() deja fuera el panel de level
	# pausado) y sólo con entrada válida para esta plataforma.
	if not GameState.jugando():
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		if not Platform.has_touch():
			return
		_input_tactil(event)
	elif Platform.is_web() and (event is InputEventMouseButton or event is InputEventMouseMotion):
		# Web de escritorio: el ratón hace de joystick de prueba (bugfix T9/S2).
		_input_ratón(event)

func _input_tactil(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var toque := event as InputEventScreenTouch
		if toque.pressed:
			if _active:
				return # un único stick: se ignoran toques extra
			_active = true
			_index = toque.index
			_origin = _pos_en_canvas(toque.position)
			_stick = Vector2.ZERO
			direccion = Vector2.ZERO
			queue_redraw()
		elif toque.index == _index:
			_active = false
			_index = -1
			direccion = Vector2.ZERO
			queue_redraw()
	elif event is InputEventScreenDrag:
		var arrastre := event as InputEventScreenDrag
		if not _active or arrastre.index != _index:
			return
		var delta: Vector2 = _pos_en_canvas(arrastre.position) - _origin
		if delta.length() > _radius:
			delta = delta.normalized() * _radius
		_stick = delta
		direccion = delta / _radius # analógica, longitud <= 1
		queue_redraw()

## Ratón (sólo web): botón izquierdo = toque, movimiento = arrastre.
func _input_ratón(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index != MOUSE_BUTTON_LEFT:
			return
		if button.pressed:
			if _active or _activo_ratón:
				return # un único stick: se ignoran pulsaciones extra
			_activo_ratón = true
			_origin = _pos_en_canvas(button.position)
			_stick = Vector2.ZERO
			direccion = Vector2.ZERO
			queue_redraw()
		elif _activo_ratón:
			_activo_ratón = false
			direccion = Vector2.ZERO
			queue_redraw()
	elif event is InputEventMouseMotion and _activo_ratón:
		var m := event as InputEventMouseMotion
		var delta: Vector2 = _pos_en_canvas(m.position) - _origin
		if delta.length() > _radius:
			delta = delta.normalized() * _radius
		_stick = delta
		direccion = delta / _radius # analógica, longitud <= 1
		queue_redraw()

func _draw() -> void:
	if not (_active or _activo_ratón):
		return
	var palette: Palette = GameState.PALETTE
	# Base: halo + aro; stick: círculo verde de la paleta.
	draw_circle(_origin, _radius * 1.35, Color(palette.cian.r, palette.cian.g, palette.cian.b, 0.15))
	draw_circle(_origin, _radius, Color(palette.cian_oscuro.r, palette.cian_oscuro.g, palette.cian_oscuro.b, 0.5))
	draw_circle(_origin + _stick, _radius * 0.45, Color(palette.verde.r, palette.verde.g, palette.verde.b, 0.85))

## Resetea el stick a "sin tocar" (táctil y ratón-web): dirección a cero y
## ningún arrastre active. Lo llama el panel de level al open_ (bugfix
## cementerio S1): el soltado ocurrido durante la pausa no llega a este node
## (pausable), así que sin este reseteo la última dirección quedaba pegada y
## el player seguía avanzando al reanudar. Exige un toque nuevo para moverse.
func reiniciar() -> void:
	_active = false
	_activo_ratón = false
	_index = -1
	_origin = Vector2.ZERO
	_stick = Vector2.ZERO
	direccion = Vector2.ZERO
	queue_redraw()