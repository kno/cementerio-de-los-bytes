extends CanvasLayer
## Character selection (Phase 4, T17): cards per CharacterData with unlock
## cost in crypto-bits; emits `elegido(id)` and `volver_solicitado`.

signal elegido(id: String)
signal volver_solicitado

var _titulo: Label
var _cryptos: Label
var _lista: VBoxContainer

func _ready() -> void:
	layer = 25
	_build()

func _build() -> void:
	var palette: Palette = GameState.PALETTE
	var fondo := ColorRect.new()
	fondo.color = palette.background
	fondo.modulate.a = 0.8
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	var margen := MarginContainer.new()
	margen.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(margen)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	margen.add_child(centro)
	var ventana := PanelContainer.new()
	ventana.set_anchors_preset(Control.PRESET_CENTER)
	ventana.custom_minimum_size = Vector2(168, 0)
	centro.add_child(ventana)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	ventana.add_child(col)
	_titulo = Label.new()
	_titulo.text = tr("PANEL_CHAR_TITLE")
	_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_titulo.add_theme_font_size_override("font_size", 12)
	_titulo.add_theme_color_override("font_color", palette.cian)
	col.add_child(_titulo)
	_cryptos = Label.new()
	_cryptos.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cryptos.add_theme_font_size_override("font_size", 9)
	_cryptos.add_theme_color_override("font_color", palette.amarillo)
	col.add_child(_cryptos)
	_lista = VBoxContainer.new()
	_lista.add_theme_constant_override("separation", 3)
	# Bounded scroll area (same rationale as shop_panel): the cards list
	# scrolls inside a fixed-height region; the shell (≈ 299 px) fits the
	# smallest viewport (320 px) and the wrapper keeps it centered.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 200)
	col.add_child(scroll)
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_lista)
	var volver := Button.new()
	volver.text = tr("BTN_BACK")
	volver.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 3)
		volver_solicitado.emit())
	col.add_child(volver)
	_refresh()
	UIManager.apply_safe_area(margen)

func _refresh() -> void:
	for h in _lista.get_children():
		h.queue_free()
	_cryptos.text = tr("SHOP_CRYPTOS") % SaveManager.get_crypto_bits()
	for ch in CharacterDataLoader.all():
		var unlocked := SaveManager.is_character_unlocked(str(ch.id))
		var selected := SaveManager.get_character() == str(ch.id)
		var fila := PanelContainer.new()
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 1)
		fila.add_child(col)
		var nom := Label.new()
		nom.text = tr(ch.nombre_clave)
		nom.add_theme_font_size_override("font_size", 10)
		nom.add_theme_color_override("font_color", Color(ch.tinte))
		col.add_child(nom)
		var desc := Label.new()
		desc.text = tr(ch.descripcion_clave)
		desc.add_theme_font_size_override("font_size", 8)
		desc.add_theme_color_override("font_color", GameState.PALETTE.gris)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(desc)
		var stats := Label.new()
		stats.text = tr("CHAR_STATS") % [int(round(float(ch.vida_mult) * 100)), \
				int(round(float(ch.dano_mult) * 100)), \
				int(round(float(ch.velocidad_mult) * 100)), \
				int(round(float(ch.magnet_mult) * 100))]
		stats.add_theme_font_size_override("font_size", 8)
		# Autowrap: the stats line is wider than the scroll region and
		# horizontal scroll is disabled; wrapping keeps it readable without
		# overflowing the bounded list area.
		stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(stats)
		var boton := Button.new()
		if selected:
			boton.text = tr("BTN_SELECTED")
			boton.pressed.connect(func() -> void:
				AudioManager.play_sfx("confirm", 4)
				elegido.emit(str(ch.id)))
		elif unlocked:
			boton.text = tr("BTN_SELECT")
			boton.pressed.connect(func() -> void:
				AudioManager.play_sfx("confirm", 4)
				SaveManager.set_character(str(ch.id))
				elegido.emit(str(ch.id)))
		else:
			var costo := int(ch.costo_desbloqueo)
			boton.text = tr("BTN_UNLOCK_COST") % costo
			boton.disabled = SaveManager.get_crypto_bits() < costo
			boton.pressed.connect(func() -> void:
				if SaveManager.buy_character(costo):
					SaveManager.unlock_character(str(ch.id))
					SaveManager.set_character(str(ch.id))
					AudioManager.play_sfx("level_up", 4)
					elegido.emit(str(ch.id))
				else:
					AudioManager.play_sfx("error", 3)
					_refresh())
		col.add_child(boton)
		_lista.add_child(fila)
