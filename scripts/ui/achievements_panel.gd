extends CanvasLayer
## Achievements screen (Phase 4, T18/S4): lists the achievements with their
## unlocked state; emits `cerrado` when closed.

signal cerrado

func _ready() -> void:
	layer = 30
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
	var titulo := Label.new()
	titulo.text = tr("PANEL_ACH_TITLE")
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 12)
	titulo.add_theme_color_override("font_color", palette.cian)
	col.add_child(titulo)
	# Bounded scroll area (same rationale as shop_panel): the achievements
	# list scrolls inside a fixed-height region; the shell (≈ 283 px) fits
	# the smallest viewport (320 px) and the wrapper keeps it centered.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 200)
	col.add_child(scroll)
	var lista := VBoxContainer.new()
	lista.add_theme_constant_override("separation", 3)
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(lista)
	for a in Achievements.LISTA:
		var id := str(a["id"])
		var fila := PanelContainer.new()
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 4)
		fila.add_child(hbox)
		var texts := VBoxContainer.new()
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(texts)
		var nom := Label.new()
		var unlocked := SaveManager.is_achievement_unlocked(id)
		nom.text = ("[x] " if unlocked else "[  ] ") + tr(str(a["nombre_clave"]))
		nom.add_theme_font_size_override("font_size", 9)
		nom.add_theme_color_override("font_color", palette.verde if unlocked else GameState.PALETTE.gris)
		nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texts.add_child(nom)
		var desc := Label.new()
		desc.text = tr(str(a["descripcion_clave"]))
		desc.add_theme_font_size_override("font_size", 8)
		desc.add_theme_color_override("font_color", GameState.PALETTE.gris)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texts.add_child(desc)
		var marca := Label.new()
		marca.text = "OK" if unlocked else "--"
		marca.add_theme_font_size_override("font_size", 9)
		marca.add_theme_color_override("font_color", palette.verde if unlocked else GameState.PALETTE.gris)
		hbox.add_child(marca)
		lista.add_child(fila)
	var cerrar := Button.new()
	cerrar.text = tr("BTN_CLOSE")
	cerrar.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 3)
		cerrado.emit())
	col.add_child(cerrar)
	UIManager.apply_safe_area(margen)
