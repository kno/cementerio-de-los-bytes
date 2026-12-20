extends Control
## FLOATING touch joystick: only appears on touchscreens. It arises where
## it is touched, is dragged (analog direction in `direccion`) and disappears
## on release. The visual node always occupies >= 48 px in screen scale.

var direccion := Vector2.ZERO

var _active := false
var _index := -1
var _origin := Vector2.ZERO
var _stick := Vector2.ZERO
var _radius := 24.0
## Mouse drag as a test joystick on desktop web: internal index separate
## from the real touch (only in Web export, Platform.is_web()).
var _activo_ratón := false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radius = _compute_radius()
	# player.gd looks up the stick by this group: without it the direction
	# does not reach the player (web touch bugfix T9/S1).
	add_to_group("touch_joystick")

## >= 48 px in screen scale: logical radius = 48 / screen scale
## (with the real scale the node never falls below 48 physical px).
func _compute_radius() -> float:
	var escala := 1.0
	var vp := get_viewport()
	if vp != null and vp.content_scale_factor > 0.01:
		escala = vp.content_scale_factor
	return clampf(48.0 / escala, 12.0, 48.0)

## Converts an event position (window space: InputEvent.position's space)
## to the canvas space where _draw() draws:
## get_canvas_transform() maps canvas -> window, so its affine inverse
## carries window -> canvas. Needed with canvas_items stretch + integer
## scale + centering (mobile web): window ≠ viewport and, without this
## conversion, the joystick base appears offset from the finger, with an
## error that grows with the distance to the origin. Static and with a
## testable signature for the unit test with synthetic transforms
## (tools/check_project.gd T12a).
static func ventana_a_canvas(pos_ventana: Vector2, canvas_transform: Transform2D) -> Vector2:
	return canvas_transform.affine_inverse() * pos_ventana

## Single helper of the three input paths (touch down, drag and mouse
## web): event position -> _draw() drawing space. Without viewport
## (node out of the tree) the position is returned as-is.
func _pos_en_canvas(pos_ventana: Vector2) -> Vector2:
	var vp := get_viewport()
	if vp == null:
		return pos_ventana
	return ventana_a_canvas(pos_ventana, vp.get_canvas_transform())

func _input(event: InputEvent) -> void:
	# Only during the run (the jugando() gate leaves out the paused level
	# panel) and only with input valid for this platform.
	if not GameState.jugando():
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		if not Platform.has_touch():
			return
		_input_tactil(event)
	elif Platform.is_web() and (event is InputEventMouseButton or event is InputEventMouseMotion):
		# Desktop web: the mouse acts as a test joystick (bugfix T9/S2).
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
	# Base: halo + ring; stick: green circle of the palette.
	draw_circle(_origin, _radius * 1.35, Color(palette.cian.r, palette.cian.g, palette.cian.b, 0.15))
	draw_circle(_origin, _radius, Color(palette.cian_oscuro.r, palette.cian_oscuro.g, palette.cian_oscuro.b, 0.5))
	draw_circle(_origin + _stick, _radius * 0.45, Color(palette.verde.r, palette.verde.g, palette.verde.b, 0.85))

## Resets the stick to "untouched" (touch and mouse-web): direction to zero
## and no active drag. Called by the level panel on open_ (cemetery bugfix
## S1): the release occurring during the pause does not reach this node
## (pausable), so without this reset the last direction stayed stuck and
## the player kept moving on resume. Requires a new touch to move.
func reiniciar() -> void:
	_active = false
	_activo_ratón = false
	_index = -1
	_origin = Vector2.ZERO
	_stick = Vector2.ZERO
	direccion = Vector2.ZERO
	queue_redraw()