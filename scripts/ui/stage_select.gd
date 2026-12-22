extends CanvasLayer
## Stage selection (T7, S8): cards of the 5 stages with progressive
## unlocking (SaveManager: stage_unlocked) and best result per stage.
## It only emits signals: navigation is wired by main.gd.

signal stage_chosen(index: int)
signal volver_solicitado

var _cards: VBoxContainer
var _notice: Label
var _notice_t := 0.0

func _ready() -> void:
	layer = 10
	_cards = %Tarjetas
	_notice = %Notice
	_notice.visible = false
	# Godot does not auto-translate scene text: keys are resolved
	# here at runtime (cemetery bugfix-playtest2 S1).
	%Title.text = tr("STAGE_SELECT_TITLE")
	%BotonVolver.text = tr("BTN_BACK")
	# Narrow canvases (320 px tall): the theme Button styleboxes carry 17 px
	# vertical margins (touch kit) and the two-line cards overflowed a 320 px
	# canvas. Compact the list: tight stylebox margins (4-6 vertical) on cards
	# and Volver, font 8, one line per stage, card separation 2, so the whole
	# column fits without scrolling (5 cards <= 44 px + Volver <= 44 px +
	# separations <= 320 px total).
	_cards.add_theme_constant_override("separation", 2)
	_compactar_boton(%BotonVolver)
	UIManager.apply_safe_area($Margen)
	%BotonVolver.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 3)
		volver_solicitado.emit())
	refrescar()

## (Re)builds the cards from the catalog + SaveManager.
func refrescar() -> void:
	for h in _cards.get_children():
		_cards.remove_child(h)
		h.queue_free()
	for i in Stages.cantidad():
		var stage := Stages.fetch(i)
		var button := Button.new()
		button.custom_minimum_size = Vector2(0, 28)
		button.add_theme_font_size_override("font_size", 8)
		_compactar_boton(button)
		button.text = _text_card(i, stage)
		var desbloqueada: bool = SaveManager.stage_unlocked(i)
		button.disabled = not desbloqueada
		var index := i
		button.pressed.connect(func() -> void:
			if not desbloqueada:
				AudioManager.play_sfx("error", 3)
				_notice.text = tr("SELECCION_BLOQUEADA")
				_notice.visible = true
				_notice_t = 1.4
				return
			AudioManager.play_sfx("confirm", 3)
			stage_chosen.emit(index))
		_cards.add_child(button)

## One line per stage (name + lock/best state inline): the old two-line
## cards (name + "Bloqueada"/"Mejor: …" on their own lines) doubled the
## minimum height and overflowed the 320 px canvas.
func _text_card(index: int, stage: StageData) -> String:
	if stage == null:
		return "Etapa %d" % (index + 1)
	var nombre := tr(str(stage.name_clave))
	if not SaveManager.stage_unlocked(index):
		return nombre + " · " + tr("SELECCION_BLOQUEADA")
	var mejor: Array = SaveManager.get_best_result(index)
	if not mejor.is_empty():
		return nombre + " · " + tr("SELECCION_MEJOR") % [int(mejor[0]), _formato_time(float(mejor[1]))]
	return nombre

## Tight kit stylebox (4 px vertical margins, 1 px hard border) for a
## Button: the theme margins (17 px vertical) are the touch kit minimum and
## blow the 320 px budget; every state is overridden so a hover/focus cannot
## swap in the tall theme stylebox and shift the layout.
func _compactar_boton(b: Button) -> void:
	var p: Palette = GameState.PALETTE
	var caja := _caja_tight(p.panel, p.linea)
	var caja_off := _caja_tight(p.background, p.linea)
	var caja_focus := _caja_tight(Color(0, 0, 0, 0), p.amarillo)
	b.add_theme_stylebox_override("normal", caja)
	b.add_theme_stylebox_override("hover", caja)
	b.add_theme_stylebox_override("pressed", caja_off)
	b.add_theme_stylebox_override("disabled", caja_off)
	b.add_theme_stylebox_override("focus", caja_focus)

func _caja_tight(relleno: Color, borde: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = relleno
	s.border_color = borde
	s.set_border_width_all(1)
	s.content_margin_left = 4.0
	s.content_margin_right = 4.0
	s.content_margin_top = 4.0
	s.content_margin_bottom = 4.0
	s.anti_aliasing = false
	return s

func _formato_time(segundos: float) -> String:
	var s := int(segundos)
	return "%d:%02d" % [int(s / 60.0), s % 60]

func _process(delta: float) -> void:
	if _notice_t > 0.0:
		_notice_t -= delta
		if _notice_t <= 0.0:
			_notice.visible = false