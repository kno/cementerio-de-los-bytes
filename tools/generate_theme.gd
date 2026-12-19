extends SceneTree
## Genera resources/theme/main_theme.tres (Theme único global) con la paleta.
## Uso: godot --headless --path . -s tools/generate_theme.gd

func _initialize() -> void:
	var p: Palette = load("res://resources/palette.tres")
	var t := Theme.new()

	# Fuentes: VT323 como principal (pixel) y Inter como alternativa legible.
	var vt := FontFile.new()
	vt.load_dynamic_font("res://assets/fonts/VT323-Regular.ttf")
	vt.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	vt.hinting = TextServer.HINTING_NONE
	vt.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	t.default_font = vt
	t.default_font_size = 16
	var inter := FontFile.new()
	inter.load_dynamic_font("res://assets/fonts/Inter-Variable.ttf")
	t.set_font("font", "LabelLegible", inter)
	t.set_font_size("font_size", "LabelLegible", 10)
	t.set_type_variation("LabelLegible", "Label")

	# Botón: normal/hover/pressed/disabled/focus.
	t.set_stylebox("normal", "Button", _caja(p.panel, p.cian_oscuro))
	t.set_stylebox("hover", "Button", _caja(p.gris_oscuro, p.cian))
	t.set_stylebox("pressed", "Button", _caja(p.cian_oscuro, p.blanco))
	t.set_stylebox("disabled", "Button", _caja(p.fondo, p.gris_oscuro))
	var foco := _caja(Color(0, 0, 0, 0), p.amarillo)
	t.set_stylebox("focus", "Button", foco)
	t.set_color("font_color", "Button", p.blanco)
	t.set_color("font_hover_color", "Button", p.cian)
	t.set_color("font_pressed_color", "Button", p.blanco)
	t.set_color("font_focus_color", "Button", p.amarillo)
	t.set_color("font_disabled_color", "Button", p.gris)
	t.set_constant("h_separation", "Button", 4)

	# Etiquetas.
	t.set_color("font_color", "Label", p.blanco)
	t.set_color("font_shadow_color", "Label", p.negro)
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 1)

	# Paneles.
	t.set_stylebox("panel", "PanelContainer", _caja(p.panel, p.cian_oscuro))
	t.set_stylebox("panel", "Panel", _caja(p.panel, p.cian_oscuro))

	# Barras (vida/XP/escaneo); el color de relleno se puede sobreescribir por barra.
	t.set_stylebox("background", "ProgressBar", _caja(p.fondo, p.gris_oscuro, 1))
	t.set_stylebox("fill", "ProgressBar", _caja(p.verde, p.verde, 0))
	t.set_color("font_color", "ProgressBar", p.blanco)
	t.set_constant("outline_size", "ProgressBar", 0)

	# Sliders (volúmenes).
	t.set_stylebox("slider", "HSlider", _caja(p.fondo, p.gris_oscuro, 1))
	t.set_stylebox("grabber_area", "HSlider", _caja(p.cian_oscuro, p.cian_oscuro, 0))
	t.set_stylebox("grabber_area_highlight", "HSlider", _caja(p.cian, p.cian, 0))

	# Tooltips.
	t.set_stylebox("panel", "TooltipPanel", _caja(p.fondo, p.amarillo))
	t.set_color("font_color", "TooltipLabel", p.amarillo)
	t.set_font_size("font_size", "TooltipLabel", 14)

	var err := ResourceSaver.save(t, "res://resources/theme/main_theme.tres")
	print("Theme guardado, código de error: ", err)
	quit(0 if err == OK else 1)

## StyleBoxFlat pixel-art: esquinas rectas, borde de 1 px y margen interno.
func _caja(relleno: Color, borde: Color, ancho := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = relleno
	s.border_color = borde
	s.set_border_width_all(ancho)
	s.set_content_margin_all(4)
	s.anti_aliasing = false
	return s
