extends CanvasLayer
## Números de daño flotantes con las cifras del UI Kit v2 (Press Start 2P).
## Tipos según el kit: "critico" (CRÍTICO #FF4D5E, más grande),
## "normal" (TEXTO #E6EEFF) y "curacion" (HEALTH #7CFF5B).
## Pool de labels; suben y se desvanecen.

const POOL := 20
const DURACION := 0.7
const ALTURA := 16.0

var _pool: Array[Label] = []
var _active: Array[Dictionary] = [] # {n: Label, t: float}
## Fuente de cifras del kit (titulares/cifras en mayúsculas, S2).
var _fuente_cifras: FontFile

func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("numeros")
	_fuente_cifras = FontFile.new()
	_fuente_cifras.load_dynamic_font("res://assets/fonts/PressStart2P-Regular.ttf")
	_fuente_cifras.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	for i in POOL:
		var l := Label.new()
		l.visible = false
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _fuente_cifras != null:
			l.add_theme_font_override("font", _fuente_cifras)
		add_child(l)
		_pool.append(l)

## pos_world en coordenadas de world; type según los constantes de arriba.
func display(pos_world: Vector2, text: String, type := "normal") -> void:
	var l: Label
	if _pool.is_empty():
		if _active.is_empty():
			return
		l = _active[0].n # se reutiliza la más antigua
		_active.pop_front()
	else:
		l = _pool.pop_back()
	l.text = text
	match type:
		"critico":
			l.add_theme_color_override("font_color", GameState.PALETTE.critico)
			l.add_theme_font_size_override("font_size", 16)
		"curacion":
			l.add_theme_color_override("font_color", GameState.PALETTE.verde)
			l.add_theme_font_size_override("font_size", 12)
		_:
			l.add_theme_color_override("font_color", GameState.PALETTE.text)
			l.add_theme_font_size_override("font_size", 12)
	var pantalla: Vector2 = get_viewport().get_canvas_transform() * pos_world
	l.position = pantalla + Vector2(randf_range(-3.0, 3.0), -6.0)
	l.modulate.a = 1.0
	l.visible = true
	_active.append({"n": l, "t": 0.0})

func _process(delta: float) -> void:
	for i in range(_active.size() - 1, -1, -1):
		var a: Dictionary = _active[i]
		a.t += delta
		var l: Label = a.n
		if a.t >= DURACION:
			l.visible = false
			_pool.append(l)
			_active.remove_at(i)
			continue
		l.position.y -= ALTURA * delta
		l.modulate.a = 1.0 - a.t / DURACION