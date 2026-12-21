extends CanvasLayer
## Control Panel (Phase 4, T16/S2): list of permanent upgrades bought with
## crypto-bits. Emits `cerrado` when closed; navigation by keyboard/gamepad/
## touch (buttons >= 44 px via theme). UI Kit v2 aesthetics.

signal cerrado

var _titulo: Label
var _cryptos: Label
var _lista: VBoxContainer
var _boton_cerrar: Button

func _ready() -> void:
	layer = 30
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
	col.add_theme_constant_override("separation", 4)
	ventana.add_child(col)
	_titulo = Label.new()
	_titulo.text = tr("PANEL_SHOP_TITLE")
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
	# Bounded scroll area: the upgrade list is taller than the viewport, so
	# it scrolls inside a fixed-height region; the shell (header + list +
	# close ≈ 302 px) then fits the smallest viewport (320 px) and the
	# MarginContainer+CenterContainer wrapper keeps it centered. The size
	# flags (same pattern as level_up_panel) lay the list out at the full
	# scroll width instead of its narrower minimum. Buttons keep their
	# >= 44 px touch size from the theme.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 200)
	col.add_child(scroll)
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_lista)
	_boton_cerrar = Button.new()
	_boton_cerrar.text = tr("BTN_CLOSE")
	_boton_cerrar.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 3)
		cerrado.emit())
	col.add_child(_boton_cerrar)
	_refresh()
	UIManager.apply_safe_area(margen)

## Rebuilds the list from resources/shop/*.tres and the persisted levels.
func _refresh() -> void:
	for h in _lista.get_children():
		h.queue_free()
	_cryptos.text = tr("SHOP_CRYPTOS") % SaveManager.get_crypto_bits()
	var dir := DirAccess.open("res://resources/shop")
	if dir == null:
		return
	var rutas: Array = []
	for f in dir.get_files():
		# Exported builds list .tres as .tres.remap; load the original path
		# so ResourceLoader resolves the remap file.
		if f.ends_with(".tres") or f.ends_with(".tres.remap"):
			var nombre := f.trim_suffix(".remap")
			rutas.append("res://resources/shop/" + nombre)
	rutas.sort()
	for r in rutas:
		var up: ShopUpgrade = load(r)
		if up == null:
			continue
		var lvl := SaveManager.get_shop_level(up.id)
		var fila := PanelContainer.new()
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 4)
		fila.add_child(hbox)
		var texts := VBoxContainer.new()
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(texts)
		var nom := Label.new()
		nom.text = "%s · %s" % [tr(up.nombre_clave), tr("SHOP_LEVEL_LINE") % [lvl, up.max_niveles]]
		nom.add_theme_font_size_override("font_size", 9)
		nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texts.add_child(nom)
		var desc := Label.new()
		desc.text = tr(up.descripcion_clave)
		desc.add_theme_font_size_override("font_size", 8)
		desc.add_theme_color_override("font_color", GameState.PALETTE.gris)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texts.add_child(desc)
		var boton := Button.new()
		if lvl >= up.max_niveles:
			boton.text = tr("SHOP_MAX")
			boton.disabled = true
		else:
			var costo := SaveManager.shop_cost(up)
			boton.text = tr("SHOP_COST") % costo
			boton.disabled = SaveManager.get_crypto_bits() < costo
			boton.pressed.connect(func() -> void:
				if SaveManager.buy_upgrade(up):
					AudioManager.play_sfx("level_up", 4)
				else:
					AudioManager.play_sfx("error", 3)
				_refresh())
		hbox.add_child(boton)
		_lista.add_child(fila)
