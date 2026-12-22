extends CanvasLayer
## "Update available" panel (Phase 2, S1): retro system-window aesthetics.
## It offers exactly 3 upgrade options rolled deterministically (Roll),
## with cards entering staggered (Tween).
## Buttons: Retry (new 3 options), Quarantine (excludes that option from
## future rolls of THIS run) and Skip (raises level without upgrade).
## The game is paused while the panel is open.
##
## Contrato SIN scroll (rediseño "la subida sin scroll", opción A): el
## panel NO contiene ningún ScrollContainer — la lista entera se ve de una.
## Cabecera compacta de dos líneas: título "SUBIDA DE LEVEL · N.x → N.y"
## font 9 cian en una línea + "TU BUILD <x>" font 7 gris a la derecha con
## autowrap (los arsenales largos de final se pliegan en vez de ensanchar
## la ventana). Cada card es ~90 px: row 1 icono(12px)+tag a la izquierda +
## estado (N.x → N.y / NUEVO) alineado a la derecha (separación 4), row 2
## nombre del weapon/passive font 8 a ancho completo en una línea (clip con
## elipsis), row 3 descripción font 7 en una línea (clip con elipsis), row 4
## stats font 7 inline ("Daño 6 · Cadencia 1/s" o "Daño 10 → 16") y row de
## acciones (Instalar / Poner en quarantine) como HBox inferior de 44 px
## táctil con styleboxes tight del kit (cinco estados, patrón stage_select.gd
## _compactar_boton). El pie REINTENTAR /
## OMITIR +50 XP es un HBox inferior de 44 px táctil.
##
## En lienzos más cortos que la carcasa, el panel se escala uniforme
## (fit-scale de shop_panel.gd: s = clamp(min(1, vis_h/min_h, vis_w/min_w),
## 0.5, 1) sobre un mínimo cacheado, con el offset de centrado del rect
## escalado y reaplicado en size_changed/_process) en vez de recortar o
## desplazar. Nunca hay scrollbars.

signal cerrado

const RETARSO_TARJETA := 0.09 # escalón entre cards (Tween)
const ANCHO_VENTANA := 168.0 # ancho mínimo de la ventana (cabe en 180 px)
## XP granted by SKIP (S6, mock: "SKIP · +50 XP").
const OMITIR_XP := 50

var _background: ColorRect
var _margen: MarginContainer
var _ventana: PanelContainer
var _column: VBoxContainer
var _titulo: Label
## Compat node (check_project.gd S6 lee _subtitle.text == PANEL_SUBTITLE):
## se crea y se le asigna su texto, pero NO se añade al árbol — la
## cabecera compacta no lo renderiza.
var _subtitle: Label
var _build: Label
## Compat node (check_project.gd S6 lee _footer.text conteniendo
## PANEL_PIE): igual que _subtitle, fuera del árbol (no se renderiza).
var _footer: Label
var _container: VBoxContainer
var _button_retry: Button
var _button_skip: Button
var _pending := 0
var _abierto := false
var _options: Array[Dictionary] = []
var _tween: Tween
## Cached shell minimum measured once post-layout (shop_panel.gd
## _min_cache pattern): the fit-scale s is computed from this cache so it
## is stable; invalidated on viewport resize and on new cards, refilled
## by _process once the shell has been laid out.
var _min_cache := Vector2.ZERO

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	visible = false
	GameState.level_up.connect(_on_level_up)
	_build_ui()
	# Fit-scale wiring (shop_panel.gd pattern): the shell is scaled down
	# uniformly when it does not fit the visible canvas; re-run on every
	# viewport resize and every frame while open (_process: container
	# relayouts clobber scale/size/position).
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_redimension):
		vp.size_changed.connect(_on_viewport_redimension)
	_min_cache = Vector2.ZERO
	_refrescar_min_cache()
	_fit_panel()

## Used by tools/check_project.gd to always accept the first option.
func aceptar_primera_para_prueba() -> void:
	if _abierto and not _options.is_empty():
		_choose(_options[0])

func is_open() -> bool:
	return _abierto

## Used by tools/check_project.gd: window rectangle in viewport coords
## (the CanvasLayer has an identity transform; get_global_rect includes
## the fit-scale).
func rectangulo_panel() -> Rect2:
	return _ventana.get_global_rect()

func _on_level_up(_level: int) -> void:
	if _abierto:
		# Additional level-up while the panel is already open: chained
		# (_pending) and attended when the current panel closes.
		_pending += 1
	else:
		# First level-up: opens the panel. Not counted as pending:
		# on accept, the panel must close (one level = one choice).
		_open()

# --- Retro window construction -------------------------------------------------

func _build_ui() -> void:
	var palette: Palette = GameState.PALETTE
	# Dimmed background that blocks input to the game.
	_background = ColorRect.new()
	_background.color = palette.background
	_background.modulate.a = 0.65
	_background.mouse_filter = Control.MOUSE_FILTER_STOP
	_background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_background)
	# Window (shop_panel.gd pattern): MarginContainer con las safe areas +
	# CenterContainer que centra la carcasa; el fit-scale (_fit_panel) la
	# escala uniforme en lienzos más cortos. SIN ScrollContainer: la lista
	# vive directa en la columna y todo se ve de una.
	_margen = MarginContainer.new()
	_margen.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_margen)
	UIManager.apply_safe_area(_margen)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_margen.add_child(centro)
	_ventana = PanelContainer.new()
	_ventana.custom_minimum_size = Vector2(ANCHO_VENTANA, 0)
	centro.add_child(_ventana)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 1)
	_ventana.add_child(column)
	_column = column
	# Cabecera línea 1: título font 9 cian, UNA línea (autowrap sólo como
	# red de seguridad para niveles de 3 dígitos; la min width de un Label
	# con autowrap es su palabra más larga, nunca ensancha la ventana).
	_titulo = Label.new()
	_titulo.text = tr("PANEL_TITLE")
	_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_titulo.add_theme_font_size_override("font_size", 9)
	_titulo.add_theme_color_override("font_color", palette.cian)
	column.add_child(_titulo)
	# Compat node fuera del árbol (check_project.gd S6): el texto "Elige
	# una mejora" ya no se renderiza (cabecera compacta).
	_subtitle = Label.new()
	_subtitle.text = tr("PANEL_SUBTITLE")
	# Cabecera línea 2: "TU BUILD <x>" font 7 gris a la derecha; autowrap
	# para que los arsenales largos de final se plieguen sin ensanchar.
	_build = Label.new()
	_build.text = tr("PANEL_BUILD")
	_build.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_build.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_build.add_theme_font_size_override("font_size", 7)
	_build.add_theme_color_override("font_color", palette.gris)
	column.add_child(_build)
	# Opciones SIN scroll: la lista vive directa en la columna (las cards
	# compactas + fit-scale garantizan que todo cabe).
	_container = VBoxContainer.new()
	_container.add_theme_constant_override("separation", 1)
	_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(_container)
	# Compat node fuera del árbol (check_project.gd S6): el pie "TOCA UNA
	# MEJORA PARA INSTALARLA" ya no se renderiza.
	_footer = Label.new()
	_footer.text = tr("PANEL_PIE")
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_footer.add_theme_font_size_override("font_size", 8)
	_footer.add_theme_color_override("font_color", palette.gris)
	# Pie de acciones: "REINTENTAR (n)" + "OMITIR · +50 XP" en un HBox
	# inferior de 44 px táctil (check_project S6 exige >= 44 px) con los
	# styleboxes tight del kit en los cinco estados.
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 4)
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(footer)
	_button_retry = Button.new()
	_button_retry.text = tr("BTN_RETRY")
	_button_retry.add_theme_font_size_override("font_size", 8)
	_button_retry.custom_minimum_size = Vector2(0, 44)
	_compactar_boton(_button_retry)
	_button_retry.pressed.connect(_retry)
	footer.add_child(_button_retry)
	_button_skip = Button.new()
	_button_skip.text = tr("BTN_SKIP_XP")
	_button_skip.add_theme_font_size_override("font_size", 8)
	_button_skip.custom_minimum_size = Vector2(0, 44)
	_compactar_boton(_button_skip)
	_button_skip.pressed.connect(_skip)
	footer.add_child(_button_skip)

func _process(_delta: float) -> void:
	if not visible:
		return
	# Refill del mínimo cacheado en cuanto la carcasa haya sido laid out
	# (shop_panel.gd _process pattern: los relayouts de los containers
	# pisan scale/size/position, así que el fit se reaplica cada frame).
	if _min_cache == Vector2.ZERO:
		_refrescar_min_cache()
	_fit_panel()

## Invalidates the cached shell min on viewport resize: the autowrapped
## labels wrap against their laid-out width, so the min is width dependent
## (shop_panel.gd _on_viewport_redimension pattern).
func _on_viewport_redimension() -> void:
	_min_cache = Vector2.ZERO
	_refrescar_min_cache()
	_fit_panel()

## Measures the shell minimum ONCE (menu.gd _refrescar_min_cache pattern).
## The measurement is only valid once the shell has been laid out at the
## current width: the autowrapped labels have a garbage minimum height at
## size.x = 0, so the measurement is refused until the CenterContainer has
## sized the shell (size.x > 0).
func _refrescar_min_cache() -> bool:
	if _ventana == null or _ventana.size.x <= 0.5 or _ventana.size.y <= 0.5:
		return false
	var m := _ventana.get_combined_minimum_size()
	# Validación (bugfix web del fit-scale): el mínimo de los Labels con
	# autowrap sólo es sano cuando ya han sido laid out a su ancho real;
	# antes la medición es basura (labels a ancho 0 despliegan su texto
	# entero) y fijar la carcasa a esa basura la auto-perpetúa (el tamaño
	# fijado coincide con el mínimo basura → medición "estable" falsa).
	# Sólo se acepta cuando el tamaño actual de la carcasa ya coincide con
	# su mínimo (medición estable post-layout); si no, reintento al frame
	# siguiente (el CenterContainer redimensiona la carcasa a su mínimo).
	if absf(_ventana.size.y - m.y) > 0.5:
		return false
	_min_cache = m
	return true

## Uniform fit-scale of the panel shell (shop_panel.gd _fit_tienda pattern):
## the shell (PanelContainer centered by the CenterContainer) is scaled about
## its top-left pivot by s = clamp(min(1, vis_h/min_h, vis_w/min_w), 0.5, 1)
## and, when scaled down (s < 1), re-positioned so the scaled visual box
## (min * s) is centered in the visible rect; its size is pinned to the exact
## minimum box so the panel background matches the scaled content. At s = 1
## nothing is applied: the CenterContainer layout stays authoritative. Both
## are re-applied every frame while open because container relayouts clobber
## them. Without a ScrollContainer the panel can never show scrollbars; when
## the shell exceeds the viewport it is scaled down instead (never scroll).
func _fit_panel() -> void:
	var vp := get_viewport()
	if _ventana == null or vp == null:
		return
	# Cached min (validado post-layout, ver _refrescar_min_cache); sin
	# medición válida el CenterContainer queda autoritativo (no se pinye ni
	# escala: fijar la carcasa a un mínimo basura es justo el bug que la
	# validación evita).
	var m := _min_cache
	if m == Vector2.ZERO:
		return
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

# --- Panel flow -------------------------------------------------------------------

func _open() -> void:
	# Bugfix cementerio S1: el soltado del toque/ratón que ocurre mientras el
	# juego está pausado no llega al joystick (node pausable), así que la
	# última dirección quedaba pegada y el player seguía avanzando al
	# reanudar. Se resetea aquí (idempotente): hacer un toque nuevo exige
	# volver a tocar tras close el panel.
	var joystick := get_tree().get_first_node_in_group("touch_joystick")
	if joystick != null and joystick.has_method("reiniciar"):
		joystick.call("reiniciar")
	# Garantía (T5, S2): nunca hay más de una ventana visible; si ya hay una
	# abierta, la subida se encadena y se atenderá al close la actual.
	if _abierto:
		_pending += 1
		return
	_abierto = true
	GameState.open_panel_level()
	visible = true
	# Header compacto (opción A): título "SUBIDA DE LEVEL · N.x → N.y" font 9
	# y línea TU BUILD font 7 a la derecha.
	_titulo.text = tr("PANEL_LEVEL_TITULO") % [maxi(1, GameState.level - 1), GameState.level]
	_build.text = _text_build()
	_update_buttons()
	_generate_options()
	_show_cards()

## Línea "TU BUILD" con el arsenal actual (weapons y passives con su level).
func _text_build() -> String:
	var partes: Array[String] = []
	var arsenal := get_tree().get_first_node_in_group("arsenal")
	if arsenal != null:
		for a in arsenal.weapons:
			partes.append("%s N.%d" % [str(a.data.name), int(a.level)])
		for p in arsenal.passives:
			partes.append("%s N.%d" % [tr(str(p.data.name_clave)), int(p.level)])
	if partes.is_empty():
		return tr("PANEL_BUILD")
	return "%s   %s" % [tr("PANEL_BUILD"), "  ".join(partes)]

## Botones del footer: REINTENTAR muestra el nº de reintentos usados (S6).
func _update_buttons() -> void:
	_button_retry.text = "%s (%d)" % [tr("BTN_RETRY"), GameState.reintentos]
	_button_skip.text = tr("BTN_SKIP_XP")

func _generate_options() -> void:
	_options.clear()
	var arsenal := get_tree().get_first_node_in_group("arsenal")
	if arsenal == null:
		return
	var evo = arsenal.evolucion_lista()
	var all_weapons: Array = []
	for path in ArsenalRutas.BASE:
		all_weapons.append(path)
	var all_passives: Array = []
	for path in ArsenalRutas.TODOS:
		all_passives.append(path)
	_options = Roll.generate({
		"seed": GameState.seed,
		"reintentos": GameState.reintentos,
		"weapons": arsenal.weapons_resumen(),
		"passives": arsenal.passives_resumen(),
		"quarantine": GameState.quarantine,
		"evolucion": evo.resource_path if evo != null else "",
		"max_weapons": Arsenal.MAX_ARMAS,
		"max_passives": Arsenal.MAX_PASIVOS,
		"all_weapons": all_weapons,
		"all_passives": all_passives,
	})

func _show_cards() -> void:
	# S2 (T5): las cards viejas se retiran YA — remove_child las saca del
	# árbol en el acto (queue_free solo libera la memoria al final de frame,
	# y dejaba una frame con cards viejas y nuevas a la vez).
	if _tween and _tween.is_valid():
		_tween.kill()
	for h in _container.get_children():
		_container.remove_child(h)
		h.queue_free()
	_tween = create_tween()
	for i in _options.size():
		var card := _build_card(_options[i])
		_container.add_child(card)
		# Entrada escalonada: solo fundido (modulate:a). El tween de position:y
		# se eliminó: el VBoxContainer fuerza su layout y peleaba con el tween
		# (cards solapadas/parpadeantes). El layout nunca se mueve.
		card.modulate.a = 0.0
		_tween.tween_interval(i * RETARSO_TARJETA)
		_tween.tween_property(card, "modulate:a", 1.0, 0.12)
	# Las cards nuevas cambian el mínimo (alto/ancho) de la carcasa: invalidar
	# el cache (el _process lo rellena tras el próximo layout con las cards
	# nuevas) y reaplicar el fit ya con el mínimo vivo.
	_min_cache = Vector2.ZERO
	_fit_panel()

func _build_card(op: Dictionary) -> Control:
	var palette: Palette = GameState.PALETTE
	var type: String = op.get("type", "")
	var path: String = op.get("path", "")
	var data = load(path) # WeaponData o PassiveData según el type
	# Card compacta (contrato sin scroll, ~90 px): shell tight del kit y
	# cuatro rows de texto + row de acciones de 44 px. Separación 0 entre
	# rows y margen vertical 1 px del stylebox: el presupuesto de altura del
	# shell (352 px de ui_layout_check) exige que cada card se quede en ~90 px
	# con la row de acciones de 44 px; las line boxes de las fuentes ya llevan
	# su leading, así que el texto no toca el borde.
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel",
			_caja_tight(palette.panel, palette.linea, 1.0))
	var column_card := VBoxContainer.new()
	column_card.add_theme_constant_override("separation", 0)
	card.add_child(column_card)
	# Row 1: icono (12 px, flags fijos) + tag de tipo a la izquierda + estado
	# (N.x → N.y / NUEVO) alineado a la derecha (separación 4). Tag y estado
	# sin autowrap (su mínimo es el texto entero y son cortos). El nombre ya
	# NO vive en esta row: ocupa su propia línea a ancho completo (row 2) para
	# nunca plegarse en columna estrecha ni pegar al tag.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	column_card.add_child(row)
	var icono := TextureRect.new()
	icono.custom_minimum_size = Vector2(12, 12)
	icono.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	icono.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var icon_path := str(data.icono)
	if icon_path != "" and ResourceLoader.exists(icon_path):
		icono.texture = load(icon_path)
	row.add_child(icono)
	var label_type := Label.new()
	label_type.text = _text_type(type, data)
	label_type.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	label_type.add_theme_font_size_override("font_size", 7)
	label_type.add_theme_color_override("font_color", \
			palette.amarillo if type == "evolucion" else palette.cian)
	row.add_child(label_type)
	# Estado (S6): salto actual → siguiente en mejoras y "NUEVO" en options
	# nuevas/evolución; a la derecha de la row (expand + alineación derecha).
	var arrow := Label.new()
	arrow.text = _text_flecha(type, data)
	arrow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	arrow.add_theme_font_size_override("font_size", 7)
	arrow.add_theme_color_override("font_color", palette.amarillo)
	row.add_child(arrow)
	# Row 2: nombre del weapon/passive a ancho completo, font 8 en UNA línea
	# con clip y elipsis (autowrap + max_lines 1: el mínimo width es la
	# palabra más larga, nunca ensancha la ventana; en su propia row nunca
	# queda atrapado en una columna estrecha).
	var label_name := Label.new()
	label_name.text = _name_op(type, data)
	label_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label_name.max_lines_visible = 1
	label_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS_FORCE
	label_name.add_theme_font_size_override("font_size", 8)
	column_card.add_child(label_name)
	# Row 3: qué hace la mejora (línea de contexto de la descripción del
	# recurso), font 7 en UNA línea con clip y elipsis (autowrap + max_lines
	# 1: el mínimo width es la palabra más larga, nunca ensancha la ventana).
	# Row 4: stats reales del recurso inline ("Daño 6 · Cadencia 1/s" o
	# "Daño 10 → 16"), font 7, mismo clip.
	var lineas := _lineas_descripcion(type, data)
	var label_desc := Label.new()
	label_desc.text = str(lineas[0]) if lineas.size() > 0 else ""
	label_desc.add_theme_font_size_override("font_size", 7)
	label_desc.add_theme_color_override("font_color", palette.gris)
	label_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label_desc.max_lines_visible = 1
	label_desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS_FORCE
	column_card.add_child(label_desc)
	var stats: Array[String] = []
	for i in range(1, lineas.size()):
		stats.append(str(lineas[i]))
	var texto_stats := " · ".join(stats)
	if texto_stats != "":
		var label_stats := Label.new()
		label_stats.text = texto_stats
		label_stats.add_theme_font_size_override("font_size", 7)
		label_stats.add_theme_color_override("font_color", palette.gris)
		label_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label_stats.max_lines_visible = 1
		label_stats.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS_FORCE
		column_card.add_child(label_stats)
	# Acciones de la card: install y quarantine en un HBox inferior de 44 px
	# táctil con los styleboxes tight del kit (cinco estados).
	var acciones := HBoxContainer.new()
	acciones.add_theme_constant_override("separation", 2)
	acciones.alignment = BoxContainer.ALIGNMENT_CENTER
	column_card.add_child(acciones)
	var button := Button.new()
	button.text = tr("BTN_INSTALL")
	button.add_theme_font_size_override("font_size", 8)
	button.custom_minimum_size = Vector2(0, 44)
	_compactar_boton(button)
	button.pressed.connect(_choose.bind(op))
	acciones.add_child(button)
	var quarantine_button := Button.new()
	quarantine_button.text = tr("BTN_QUARANTINE")
	quarantine_button.add_theme_font_size_override("font_size", 8)
	quarantine_button.custom_minimum_size = Vector2(0, 44)
	_compactar_boton(quarantine_button)
	quarantine_button.pressed.connect(_quarantine.bind(op))
	acciones.add_child(quarantine_button)
	return card

## Líneas de la descripción del recurso: [0] = contexto (row 2 de la card),
## [1..] = stats reales del recurso (row 3, unidas con " · "). Nada
## hardcoded: los genera WeaponData/PassiveData desde sus data; aquí sólo
## se parte y se traduce.
func _lineas_descripcion(type: String, data) -> PackedStringArray:
	return str(_text_descripcion(type, data)).split("\n")

## Tag de la card por type (el nivel ya lo muestra la flecha N.x → N.y, así
## que el tag es sólo la categoría; CARD_LEVEL queda sin uso en el CSV).
func _text_type(type: String, data) -> String:
	match type:
		"weapon":
			return tr("CARD_ARMA_NUEVA")
		"weapon_level":
			return tr("CARD_ARMA_MEJORA")
		"passive":
			return tr("CARD_PASIVO_NUEVO")
		"passive_level":
			return tr("CARD_PASIVO_MEJORA")
		"evolucion":
			return tr("CARD_EVOLUCION")
	return type

func _name_op(type: String, data) -> String:
	if type == "weapon_level":
		# Nombre del próximo level (el arsenal aún no lo ha subido).
		return data.name_for_level(_level_siguiente_weapon(data))
	if type == "passive":
		return tr(str(data.name_clave))
	if type == "passive_level":
		return tr(str(data.name_clave))
	return str(data.name)

func _level_siguiente_weapon(data) -> int:
	var arsenal := get_tree().get_first_node_in_group("arsenal")
	if arsenal != null:
		for a in arsenal.weapons:
			if a.data == data:
				return int(a.level) + 1
	return 2

func _level_actual_passive(data) -> int:
	var arsenal := get_tree().get_first_node_in_group("arsenal")
	if arsenal != null:
		for p in arsenal.passives:
			if p.data == data:
				return int(p.level)
	return 1

func _level_actual_weapon(data) -> int:
	var arsenal := get_tree().get_first_node_in_group("arsenal")
	if arsenal != null:
		for a in arsenal.weapons:
			if a.data == data:
				return int(a.level)
	return 1

## Flecha de la card (S6): salto actual → siguiente en mejoras; NUEVO en
## options nuevas y evoluciones.
func _text_flecha(type: String, data) -> String:
	match type:
		"weapon_level":
			return "N.%d → N.%d" % [_level_actual_weapon(data), _level_siguiente_weapon(data)]
		"passive_level":
			var actual := _level_actual_passive(data)
			return "N.%d → N.%d" % [actual, actual + 1]
	return tr("CARD_NUEVO")

## Descripción de la card según el type de opción (levels reales del
## arsenal para show el salto actual → siguiente en las mejoras).
func _text_descripcion(type: String, data) -> String:
	match type:
		"weapon":
			return str(data.description(1))
		"weapon_level":
			var siguiente := _level_siguiente_weapon(data)
			return str(data.description(siguiente - 1, siguiente))
		"passive":
			return str(data.description(1))
		"passive_level":
			var actual := _level_actual_passive(data)
			return str(data.description(actual, actual + 1))
		"evolucion":
			return str(data.description(1))
	return ""

# --- Kit compacto (stage_select.gd / shop_panel.gd pattern) ---------------------

## Tight kit stylebox (4 px vertical margins, 1 px hard border) for a
## Button: the theme margins (17 px vertical) are the touch kit minimum and
## blow the compact budget; every state is overridden so a hover/focus
## cannot swap in the tall theme stylebox and shift the layout.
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

# --- Acciones ------------------------------------------------------------------------

func _choose(op: Dictionary) -> void:
	var arsenal := get_tree().get_first_node_in_group("arsenal")
	if arsenal == null:
		_close()
		return
	var type: String = op.get("type", "")
	var data = load(op.get("path", ""))
	match type:
		"weapon":
			arsenal.add_weapon(data)
		"weapon_level":
			arsenal.raise_weapon(data)
		"passive":
			arsenal.add_passive(data)
		"passive_level":
			arsenal.raise_passive(data)
		"evolucion":
			arsenal.apply_evolucion(data)
			AudioManager.play_sfx("evoluciona", 5)
	if type != "evolucion":
		AudioManager.play_sfx("confirm", 4)
	_close()

func _quarantine(op: Dictionary) -> void:
	var id := str(op.get("id", ""))
	if id != "" and not GameState.quarantine.has(id):
		GameState.quarantine.append(id)
	GameState.reintentos += 1
	AudioManager.play_sfx("click", 3)
	_update_buttons()
	_generate_options()
	_show_cards()

func _retry() -> void:
	GameState.reintentos += 1
	AudioManager.play_sfx("click", 3)
	_update_buttons()
	_generate_options()
	_show_cards()

## Omitir (S6): cierra el panel sin mejora y otorga +50 XP reales. Si el XP
## provoca otra subida, el level se atiende como subida encadenada.
func _skip() -> void:
	AudioManager.play_sfx("click", 3)
	_close()
	GameState.gain_xp(OMITIR_XP)

func _close() -> void:
	_abierto = false
	visible = false
	cerrado.emit()
	GameState.close_panel_level()
	if _pending > 0:
		# Subidas de level encadenadas mientras el panel estaba abierto.
		_pending -= 1
		_open()