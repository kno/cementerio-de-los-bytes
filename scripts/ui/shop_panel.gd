extends CanvasLayer
## Control Panel (Phase 4, T16/S2): list of permanent upgrades bought with
## crypto-bits. Emits `cerrado` when closed; navigation by keyboard/gamepad/
## touch (buy buttons >= 44 px). UI Kit v2 aesthetics.
##
## No-scroll contract (user requirement: "la tienda debe mostrarse toda de
## una, sin scroll"): the whole list is visible at once on ANY canvas height
## — there is NO ScrollContainer anywhere in this panel. The shell
## (MarginContainer+CenterContainer) keeps it centered: header + 4 compact
## cards + close + build tag. Each card is an HBox [ VBox(name + level on
## line 1, description on line 2), buy button on the right ] with tight kit
## styleboxes (4 px vertical margins on all five states, the stage_select.gd
## _compactar_boton pattern) and card separation 2. The shell is 176 px wide
## (the 180 px logical viewport leaves no more room) and the buy button uses
## font 7 so the name+level wraps to two lines. On canvases shorter than the
## shell, the shell is uniform fit-scaled (s = clamp(min(1, vis_h/min_h,
## vis_w/min_w), 0.5, 1), the menu.gd _fit_menu pattern) and re-centered
## instead of clipping or scrolling; s = 1 on tall canvases leaves the look
## untouched.

signal cerrado

## Build identifier shown at the bottom of the shell: cache disputes are
## decidable from a screenshot (which build rendered it).
const BUILD_TAG := "build v616f684"

var _titulo: Label
var _cryptos: Label
var _lista: VBoxContainer
var _boton_cerrar: Button
var _ventana: PanelContainer
## Cached shell minimum measured once after layout (menu.gd _min_cache
## pattern): the fit-scale s is computed from this cache so it is stable;
## invalidated on viewport resize and refilled by _process once the shell
## has been laid out at the current width.
var _min_cache := Vector2.ZERO

func _ready() -> void:
	layer = 30
	_build()
	# Fit-scale wiring (menu.gd _fit_menu pattern): the shell is scaled down
	# uniformly when it does not fit the visible canvas; re-run on every
	# viewport resize, once more deferred (post-layout) and every frame
	# (_process: container relayouts clobber scale/size/position).
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_redimension):
		vp.size_changed.connect(_on_viewport_redimension)
	_min_cache = Vector2.ZERO
	_fit_tienda()
	call_deferred("_refrescar_min_cache")
	call_deferred("_fit_tienda")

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
	ventana.custom_minimum_size = Vector2(176, 0)
	centro.add_child(ventana)
	_ventana = ventana
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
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
	# No scroll: the list lives directly in the column, so every card is
	# visible at once. The compact cards + header + close (289 px measured)
	# fit the smallest viewport (320 px) without a ScrollContainer; the
	# wrapper keeps the shell centered on any canvas.
	_lista = VBoxContainer.new()
	_lista.add_theme_constant_override("separation", 2)
	col.add_child(_lista)
	_boton_cerrar = Button.new()
	_boton_cerrar.text = tr("BTN_CLOSE")
	_compactar_boton(_boton_cerrar)
	_boton_cerrar.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 3)
		cerrado.emit())
	col.add_child(_boton_cerrar)
	# Build identifier at the bottom of the shell (below the close button):
	# small and dim (font 6, palette gray); inside the shell so the
	# fit-scale scales it too. Hardcoded const: it must never be translated
	# or reformatted (it identifies the exact build in a screenshot).
	var build_tag := Label.new()
	build_tag.text = BUILD_TAG
	build_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	build_tag.add_theme_font_size_override("font_size", 6)
	build_tag.add_theme_color_override("font_color", palette.gris)
	col.add_child(build_tag)
	_refresh()
	UIManager.apply_safe_area(margen)

## Rebuilds the list from resources/shop/*.tres and the persisted levels.
## Each card: HBox [ VBox(name + "Nivel X/Y" on line 1, description on line
## 2), buy button on the right (44 px touch height) ]. No scroll: the four
## cards always fit the viewport at once.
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
		# Kit card shell with a tighter vertical margin (2 px) than the theme
		# panel (4 px): the button's five states keep the 4-6 px kit margin;
		# the card only needs to hug its two text lines to stay in budget.
		fila.add_theme_stylebox_override("panel",
				_caja_tight(GameState.PALETTE.panel, GameState.PALETTE.linea, 2.0))
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 4)
		fila.add_child(hbox)
		var texts := VBoxContainer.new()
		texts.add_theme_constant_override("separation", 1)
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(texts)
		var nom := Label.new()
		nom.text = "%s · %s" % [tr(up.nombre_clave), tr("SHOP_LEVEL_LINE") % [lvl, up.max_niveles]]
		nom.add_theme_font_size_override("font_size", 8)
		nom.add_theme_color_override("font_color", _color_nombre(up.id))
		nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texts.add_child(nom)
		var desc := Label.new()
		desc.text = tr(up.descripcion_clave)
		desc.add_theme_font_size_override("font_size", 7)
		desc.add_theme_color_override("font_color", GameState.PALETTE.gris)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texts.add_child(desc)
		var boton := Button.new()
		# Font 7 (not 8): a narrower button leaves the text column wide enough
		# for "name · Nivel X/Y" to wrap to exactly two lines at 176 px width.
		boton.add_theme_font_size_override("font_size", 7)
		# Touch height kept even with the tight stylebox (the theme's 17 px
		# vertical margins are what overflowed the 320 px canvas).
		boton.custom_minimum_size = Vector2(0, 44)
		_compactar_boton(boton)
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

## Name colour per item, from the fixed kit palette (one colour = one
## meaning): HEALTH=verde, daño/crítico=critico, sistema=cian,
## alerta=amarillo. Unknown ids fall back to the neutral text colour.
func _color_nombre(id: String) -> Color:
	var palette: Palette = GameState.PALETTE
	match id:
		"vida":
			return palette.verde
		"dano":
			return palette.critico
		"velocidad":
			return palette.cian
		"iman":
			return palette.amarillo
	return palette.text

## Tight kit stylebox (4 px vertical margins, 1 px hard border) for a
## Button: the theme margins (17 px vertical) are the touch kit minimum and
## blow the 320 px budget; every state is overridden so a hover/focus cannot
## swap in the tall theme stylebox and shift the layout (same pattern as
## stage_select.gd _compactar_boton).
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

func _caja_tight(relleno: Color, borde: Color, vertical := 4.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = relleno
	s.border_color = borde
	s.set_border_width_all(1)
	s.content_margin_left = 4.0
	s.content_margin_right = 4.0
	s.content_margin_top = vertical
	s.content_margin_bottom = vertical
	s.anti_aliasing = false
	return s

## Invalidates the cached shell min on viewport resize: the autowrapped card
## labels wrap against their laid-out width, so the min height is width
## dependent. _process refills the cache once the shell has been laid out at
## the new width (the menu.gd _on_viewport_redimension pattern).
func _on_viewport_redimension() -> void:
	_min_cache = Vector2.ZERO

func _process(_delta: float) -> void:
	if _min_cache == Vector2.ZERO:
		_refrescar_min_cache() # fills as soon as the shell is laid out
	_fit_tienda() # every frame: container relayouts clobber scale/size/position

## Measures the shell minimum ONCE (menu.gd _refrescar_min_cache pattern).
## The measurement is only valid once the shell has been laid out at the
## current width: the autowrapped card labels have a garbage minimum height
## at size.x = 0 (their whole text unwrapped), so the measurement is refused
## until the CenterContainer has sized the shell (size.x > 0). The shell
## width is fixed at 176 px by its custom_minimum_size, so one measurement
## stays valid across resizes that keep the width; below that width the
## CenterContainer clamps it and size_changed invalidates the cache anyway.
func _refrescar_min_cache() -> bool:
	if _ventana == null or _ventana.size.x <= 0.5:
		return false
	_min_cache = _ventana.get_combined_minimum_size()
	return true

## Uniform fit-scale of the shop shell (menu.gd _fit_menu pattern): the shell
## (PanelContainer centered by the CenterContainer) is scaled about its
## top-left pivot by s = clamp(min(1, vis_h/min_h, vis_w/min_w), 0.5, 1) and,
## when scaled down (s < 1), re-positioned so the scaled visual box (min * s)
## is centered in the visible rect; its size is pinned to the exact minimum
## box so the panel background matches the scaled content (the CenterContainer
## may clamp an oversized child to the canvas size, which would draw the
## background larger than the content). At s = 1 nothing is applied: the
## CenterContainer layout stays authoritative and the current look is
## untouched. Both are re-applied every frame because container relayouts
## clobber them. Without a ScrollContainer the shop can never show
## scrollbars; when the shell exceeds the viewport it is scaled down instead
## (never scroll).
func _fit_tienda() -> void:
	var vp := get_viewport()
	if _ventana == null or vp == null:
		return
	# Cached min (measured post-layout); before the first layout any live min
	# is garbage (autowrap labels at size.x = 0), so the fit is skipped until
	# the shell has been laid out once (<= 1 frame, invisible).
	var m := _min_cache
	if m == Vector2.ZERO:
		if _ventana.size.x <= 0.5:
			return
		m = _ventana.get_combined_minimum_size()
	if m.x <= 0.0 or m.y <= 0.0:
		return
	var vr := vp.get_visible_rect()
	var s := 1.0
	if m.y > 0.0:
		s = minf(s, vr.size.y / m.y)
	if m.x > 0.0:
		s = minf(s, vr.size.x / m.x)
	s = clampf(s, 0.5, 1.0)
	_ventana.scale = Vector2(s, s)
	if s < 1.0:
		_ventana.size = m
		_ventana.position = vr.position + (vr.size - m * s) / 2.0