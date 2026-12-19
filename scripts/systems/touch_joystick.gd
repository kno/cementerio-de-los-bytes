extends Control
## Joystick táctil FLOTANTE: sólo aparece en pantallas táctiles. Surge donde
## se toca, se arrastra (dirección analógica en `direccion`) y desaparece al
## soltar. El nodo visual siempre ocupa >= 48 px en escala de pantalla.

var direccion := Vector2.ZERO

var _activo := false
var _indice := -1
var _origen := Vector2.ZERO
var _palo := Vector2.ZERO
var _radio := 24.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radio = _calcular_radio()

## >= 48 px en escala de pantalla: radio lógico = 48 / escala de pantalla
## (con la escala real el nodo nunca queda por debajo de 48 px físicos).
func _calcular_radio() -> float:
	var escala := 1.0
	var vp := get_viewport()
	if vp != null and vp.content_scale_factor > 0.01:
		escala = vp.content_scale_factor
	return clampf(48.0 / escala, 12.0, 48.0)

func _input(event: InputEvent) -> void:
	# Sólo táctil y sólo durante la partida.
	if not Platform.has_touch() or not GameState.jugando():
		return
	if event is InputEventScreenTouch:
		var toque := event as InputEventScreenTouch
		if toque.pressed:
			if _activo:
				return # un único stick: se ignoran toques extra
			_activo = true
			_indice = toque.index
			_origen = toque.position
			_palo = Vector2.ZERO
			direccion = Vector2.ZERO
			queue_redraw()
		elif toque.index == _indice:
			_activo = false
			_indice = -1
			direccion = Vector2.ZERO
			queue_redraw()
	elif event is InputEventScreenDrag:
		var arrastre := event as InputEventScreenDrag
		if not _activo or arrastre.index != _indice:
			return
		var delta: Vector2 = arrastre.position - _origen
		if delta.length() > _radio:
			delta = delta.normalized() * _radio
		_palo = delta
		direccion = delta / _radio # analógica, longitud <= 1
		queue_redraw()

func _draw() -> void:
	if not _activo or not Platform.has_touch():
		return
	var palette: Palette = GameState.PALETTE
	# Base: halo + aro; palo: círculo verde de la paleta.
	draw_circle(_origen, _radio * 1.35, Color(palette.cian.r, palette.cian.g, palette.cian.b, 0.15))
	draw_circle(_origen, _radio, Color(palette.cian_oscuro.r, palette.cian_oscuro.g, palette.cian_oscuro.b, 0.5))
	draw_circle(_origen + _palo, _radio * 0.45, Color(palette.verde.r, palette.verde.g, palette.verde.b, 0.85))