extends SceneTree
## Generates resources/theme/main_theme.tres (single global Theme) with UI Kit v2
## "SENTINEL.EXE" (paleta resources/palette.gd, fuentes assets/fonts):
## - IBM Plex Mono by default: console, body and labels (12-14 px).
## - Press Start 2P in the "Title" variation: headings and figures, uppercase.
## - Botones primario/secundario (variaciones BotonPrimario/BotonSecundario)
##   with hover/pressed/disabled/focus and touch size >= 44 px.
## - Paneles #0C1424 con borde #1E2B45 de píxel duro (bisel: bordes duros
##   de 1 px sin antialiasing, esquinas rectas).
## - Tooltips sobre background con borde de sistema.
## Uso: godot --headless --path . -s tools/generate_theme.gd

## Tamaño táctil mínimo de los buttons (kit S3).
const TACTIL := 44.0
## Márgenes verticales de los buttons: garantizan el mínimo táctil con el
## cuerpo de 13 px (text + márgenes >= 44 px).
const MARGEN_BOTON_Y := 17.0
const MARGEN_BOTON_X := 4.0

func _initialize() -> void:
	var p: Palette = load("res://resources/palette.tres")
	var t := Theme.new()

	# --- Fuentes (kit S2) ---------------------------------------------------
	# IBM Plex Mono: consola, cuerpo y labels (12-14 px, interlineado 1,5
	# lo aplican los containeres de text; el Theme fija el cuerpo a 13 px).
	# FontFile importado (viaja dentro del .pck en web/móvil; el .ttf crudo no).
	var plex := load("res://assets/fonts/IBMPlexMono-Regular.ttf") as FontFile
	t.default_font = plex
	t.default_font_size = 13
	# Press Start 2P: titulares y cifras (12-36 px, solo mayúsculas; las
	# mayúsculas las exige el contenido del text, no la fuente).
	var ps2p := load("res://assets/fonts/PressStart2P-Regular.ttf") as FontFile
	ps2p.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	ps2p.hinting = TextServer.HINTING_NONE
	ps2p.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	t.set_type_variation("Title", "Label")
	t.set_font("font", "Title", ps2p)
	t.set_font_size("font_size", "Title", 12)
	t.set_color("font_color", "Title", p.text)
	t.set_color("font_shadow_color", "Title", p.negro)
	t.set_constant("shadow_offset_x", "Title", 1)
	t.set_constant("shadow_offset_y", "Title", 1)

	# --- Botones (kit S3): primario y secundario, táctil >= 44 px -----------
	# "Button" sin variación hereda el estilo secundario (las escenas actuales
	# que usan Button plano reciben el estilo secundario del kit).
	t.set_type_variation("BotonSecundario", "Button")
	t.set_type_variation("BotonPrimario", "Button")
	for type in ["Button", "BotonSecundario"]:
		t.set_stylebox("normal", type, _caja(p.panel, p.linea, MARGEN_BOTON_X, MARGEN_BOTON_Y))
		t.set_stylebox("hover", type, _caja(p.panel, p.cian, MARGEN_BOTON_X, MARGEN_BOTON_Y))
		t.set_stylebox("pressed", type, _caja(p.linea, p.text, MARGEN_BOTON_X, MARGEN_BOTON_Y))
		t.set_stylebox("disabled", type, _caja(p.background, p.linea, MARGEN_BOTON_X, MARGEN_BOTON_Y))
		t.set_color("font_color", type, p.text)
		t.set_color("font_hover_color", type, p.cian)
		t.set_color("font_pressed_color", type, p.text)
		t.set_color("font_disabled_color", type, p.linea)
	# Primario: relleno de sistema (cian) con text de background; pulsado invierte
	# (background hundido con borde y text de sistema).
	t.set_stylebox("normal", "BotonPrimario", _caja(p.cian, p.cian, MARGEN_BOTON_X, MARGEN_BOTON_Y))
	t.set_stylebox("hover", "BotonPrimario", _caja(p.cian, p.text, MARGEN_BOTON_X, MARGEN_BOTON_Y))
	t.set_stylebox("pressed", "BotonPrimario", _caja(p.background, p.cian, MARGEN_BOTON_X, MARGEN_BOTON_Y))
	t.set_stylebox("disabled", "BotonPrimario", _caja(p.background, p.linea, MARGEN_BOTON_X, MARGEN_BOTON_Y))
	t.set_color("font_color", "BotonPrimario", p.background)
	t.set_color("font_hover_color", "BotonPrimario", p.background)
	t.set_color("font_pressed_color", "BotonPrimario", p.cian)
	t.set_color("font_disabled_color", "BotonPrimario", p.linea)
	# Focus: ring de alerta (único acento permitido junto al del estado).
	for type in ["Button", "BotonPrimario", "BotonSecundario"]:
		t.set_stylebox("focus", type, _caja(Color(0, 0, 0, 0), p.amarillo, MARGEN_BOTON_X, MARGEN_BOTON_Y))
		t.set_color("font_focus_color", type, p.amarillo)
		t.set_constant("h_separation", type, 4)
	_exige_tactil(t)

	# --- Etiquetas -----------------------------------------------------------
	t.set_color("font_color", "Label", p.text)
	t.set_color("font_shadow_color", "Label", p.negro)
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 1)

	# --- Paneles: #0C1424 con borde #1E2B45 biselado de píxel (bordes duros
	# de 1 px, esquinas rectas, sin antialiasing). ---------------------------
	t.set_stylebox("panel", "PanelContainer", _caja(p.panel, p.linea))
	t.set_stylebox("panel", "Panel", _caja(p.panel, p.linea))

	# --- Barras (health/XP/scan); el color de relleno se puede sobreescribir
	# por bar (o sustituir por scripts/ui/segmented_bar.gd, kit S3).
	t.set_stylebox("background", "ProgressBar", _caja(p.background, p.linea, 4))
	t.set_stylebox("fill", "ProgressBar", _caja(p.verde, p.verde, 0))
	t.set_color("font_color", "ProgressBar", p.text)
	t.set_constant("outline_size", "ProgressBar", 0)

	# --- Sliders (volúmenes). ------------------------------------------------
	t.set_stylebox("slider", "HSlider", _caja(p.background, p.linea, 1))
	t.set_stylebox("grabber_area", "HSlider", _caja(p.linea, p.linea, 0))
	t.set_stylebox("grabber_area_highlight", "HSlider", _caja(p.cian, p.cian, 0))

	# --- Tooltips: background de pantalla con borde de sistema. -------------------
	t.set_stylebox("panel", "TooltipPanel", _caja(p.background, p.cian))
	t.set_color("font_color", "TooltipLabel", p.text)
	t.set_font_size("font_size", "TooltipLabel", 12)

	var err := ResourceSaver.save(t, "res://resources/theme/main_theme.tres")
	print("Theme guardado, código de error: ", err)
	quit(0 if err == OK else 1)

## Comprueba que un botón con este Theme alcanza el tamaño táctil del kit.
func _exige_tactil(t: Theme) -> void:
	var b := Button.new()
	b.theme = t
	b.text = "JUGAR"
	var h := b.get_combined_minimum_size().y
	if h < TACTIL:
		push_error("generate_theme: botón con mínimo %.0f px < %.0f px táctil" % [h, TACTIL])

## StyleBoxFlat pixel-art: esquinas rectas, borde duro de píxel y márgenes
## internos (el "bisel" del kit son bordes duros de 1 px sin antialiasing).
func _caja(relleno: Color, borde: Color, margen_x := 4.0, margen_y := 4.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = relleno
	s.border_color = borde
	s.set_border_width_all(1)
	s.content_margin_left = margen_x
	s.content_margin_right = margen_x
	s.content_margin_top = margen_y
	s.content_margin_bottom = margen_y
	s.anti_aliasing = false
	return s