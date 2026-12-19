extends CanvasLayer
## Números de daño flotantes con la fuente pixel del Theme (VT323).
## Tipos: "normal" (blanco), "critico" (amarillo, más grande) y
## "curacion" (verde). Pool de etiquetas; suben y se desvanecen.

const POOL := 20
const DURACION := 0.7
const ALTURA := 16.0

var _pool: Array[Label] = []
var _activos: Array[Dictionary] = [] # {n: Label, t: float}

func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("numeros")
	for i in POOL:
		var l := Label.new()
		l.visible = false
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
		_pool.append(l)

## pos_mundo en coordenadas de mundo; tipo según los constantes de arriba.
func mostrar(pos_mundo: Vector2, texto: String, tipo := "normal") -> void:
	var l: Label
	if _pool.is_empty():
		if _activos.is_empty():
			return
		l = _activos[0].n # se reutiliza la más antigua
		_activos.pop_front()
	else:
		l = _pool.pop_back()
	l.text = texto
	match tipo:
		"critico":
			l.add_theme_color_override("font_color", GameState.PALETTE.amarillo)
			l.add_theme_font_size_override("font_size", 12)
		"curacion":
			l.add_theme_color_override("font_color", GameState.PALETTE.verde)
			l.add_theme_font_size_override("font_size", 10)
		_:
			l.add_theme_color_override("font_color", GameState.PALETTE.blanco)
			l.add_theme_font_size_override("font_size", 8)
	var pantalla: Vector2 = get_viewport().get_canvas_transform() * pos_mundo
	l.position = pantalla + Vector2(randf_range(-3.0, 3.0), -6.0)
	l.modulate.a = 1.0
	l.visible = true
	_activos.append({"n": l, "t": 0.0})

func _process(delta: float) -> void:
	for i in range(_activos.size() - 1, -1, -1):
		var a: Dictionary = _activos[i]
		a.t += delta
		var l: Label = a.n
		if a.t >= DURACION:
			l.visible = false
			_pool.append(l)
			_activos.remove_at(i)
			continue
		l.position.y -= ALTURA * delta
		l.modulate.a = 1.0 - a.t / DURACION