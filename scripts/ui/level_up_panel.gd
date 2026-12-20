extends CanvasLayer
## Panel "Actualización disponible" (Fase 2, S1): estética de ventana de
## sistema retro. Ofrece exactamente 3 options de mejora sorteadas de forma
## determinista (Roll), con cards que entran escalonadas (Tween).
## Botones: Reintentar (nuevas 3 options), Poner en quarantine (excluye esa
## opción de los rolls futuros de ESTA run) y Omitir (sube level sin
## mejora). El juego está pausado mientras el panel está abierto.
##
## Orientación vertical (180x320, bugfix cementerio-bugfix-orientacion S1/S4):
## la ventana se compacta (cards en dos rows, iconos y fuentes pequeñas)
## y su tamaño se limita al viewport dentro de las zonas seguras; si el
## contenido no would_fit, las options hacen scroll. Nunca desborda la pantalla.

signal cerrado

const RETARSO_TARJETA := 0.09 # escalón entre cards (Tween)
const ANCHO_VENTANA := 168.0 # ancho de la ventana (cabe en 180 px con margen)
## XP que otorga OMITIR (S6, mock: "OMITIR · +50 XP").
const OMITIR_XP := 50

var _background: ColorRect
var _ventana: PanelContainer
var _column: VBoxContainer
var _titulo: Label
var _subtitle: Label
var _build: Label
var _footer: Label
var _scroll: ScrollContainer
var _container: VBoxContainer
var _button_retry: Button
var _button_skip: Button
var _pending := 0
var _abierto := false
var _options: Array[Dictionary] = []
var _tween: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	visible = false
	GameState.level_up.connect(_on_level_up)
	_build_ui()

## Lo usa tools/check_project.gd para aceptar siempre la primera opción.
func aceptar_primera_para_prueba() -> void:
	if _abierto and not _options.is_empty():
		_choose(_options[0])

func is_open() -> bool:
	return _abierto

## Lo usa tools/check_project.gd: rectángulo de la ventana en coords del
## viewport (el CanvasLayer has transform identidad).
func rectangulo_panel() -> Rect2:
	return _ventana.get_global_rect()

func _on_level_up(_level: int) -> void:
	if _abierto:
		# Subida adicional mientras el panel ya está abierto: se encadena
		# (_pending) y se atenderá al close el panel actual.
		_pending += 1
	else:
		# Primera subida: abre el panel. No se cuenta como pendiente:
		# al aceptar, el panel debe close_ (un level = una elección).
		_open()

# --- Construcción de la ventana retro ------------------------------------------

func _build_ui() -> void:
	var palette: Palette = GameState.PALETTE
	# Fondo oscurecido que bloquea la entrada al juego.
	_background = ColorRect.new()
	_background.color = palette.background
	_background.modulate.a = 0.65
	_background.mouse_filter = Control.MOUSE_FILTER_STOP
	_background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_background)
	# Ventana: tamaño ajustado por _ajustar_ventana() (encaja en el viewport
	# y queda centrada dentro de las zonas seguras; scroll si no would_fit).
	_ventana = PanelContainer.new()
	_ventana.custom_minimum_size = Vector2(ANCHO_VENTANA, 0)
	add_child(_ventana)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	_ventana.add_child(column)
	_column = column
	_titulo = Label.new()
	_titulo.text = tr("PANEL_TITLE")
	_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Autowrap: la cabecera "SUBIDA DE LEVEL · N.x → N.y" es larga y la
	# ventana no puede exigir más ancho del que cabe en 180 px (S6).
	_titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_titulo.add_theme_font_size_override("font_size", 12)
	_titulo.add_theme_color_override("font_color", palette.cian)
	column.add_child(_titulo)
	_subtitle = Label.new()
	_subtitle.text = tr("PANEL_SUBTITLE")
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle.add_theme_font_size_override("font_size", 9)
	_subtitle.add_theme_color_override("font_color", palette.gris)
	column.add_child(_subtitle)
	# Línea TU BUILD con el arsenal actual (S6); se rellena en _open().
	_build = Label.new()
	_build.text = tr("PANEL_BUILD")
	_build.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_build.add_theme_font_size_override("font_size", 8)
	_build.add_theme_color_override("font_color", palette.gris)
	_build.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_build)
	# Las options van en un ScrollContainer: si la ventana se viera limitada
	# por el viewport, las cards siguen accesibles con scroll vertical.
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_scroll)
	_container = VBoxContainer.new()
	_container.add_theme_constant_override("separation", 2)
	_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_container)
	# Pie "TOCA UNA MEJORA PARA INSTALARLA" (S6).
	_footer = Label.new()
	_footer.text = tr("PANEL_PIE")
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_footer.add_theme_font_size_override("font_size", 8)
	_footer.add_theme_color_override("font_color", palette.gris)
	column.add_child(_footer)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 4)
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(footer)
	# Cuerpo 8 px: "REINTENTAR (n)" + "OMITIR · +50 XP" deben caber lado a
	# lado en la ventana de 168 px sin exigir más ancho del viewport (S6).
	# El tamaño táctil (>= 44 px) lo garantizan los márgenes del theme.
	_button_retry = Button.new()
	_button_retry.text = tr("BTN_RETRY")
	_button_retry.add_theme_font_size_override("font_size", 8)
	_button_retry.pressed.connect(_retry)
	footer.add_child(_button_retry)
	_button_skip = Button.new()
	_button_skip.text = tr("BTN_SKIP_XP")
	_button_skip.add_theme_font_size_override("font_size", 8)
	_button_skip.pressed.connect(_skip)
	footer.add_child(_button_skip)
	get_viewport().size_changed.connect(_ajustar_ventana)
	# Reencuadre por frame mientras el panel está abierto: los mínimos de las
	# labels con autowrap solo son correctos después del primer layout
	# (antes de ese layout la ventana se encogía a mínimos obsoletos y
	# desbordaba el viewport; bugfound al alargar cabecera/footer de S6).
	get_tree().process_frame.connect(_reajustar_si_abierto)

func _reajustar_si_abierto() -> void:
	# S2 (advisor R3): la guarda vive sólo en el reencuadre por frame; el
	# resize/open siguen reencuadrando para que los botones no queden fuera.
	if _scroll != null and _scroll.scroll_vertical > 0:
		return
	if _abierto and _ventana != null:
		_ajustar_ventana()

## Ajusta la ventana al viewport (dentro de las zonas seguras) y la centra.
## Si el contenido supera la altura disponible, la ventana queda limitada y
## el ScrollContainer de options asume el desborde con scroll.
func _ajustar_ventana() -> void:
	if _ventana == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var m: Dictionary = UIManager.get_safe_margins()
	var disp: Vector2 = vp - Vector2(float(m["left"]) + float(m["right"]), \
			float(m["top"]) + float(m["bottom"]))
	var ancho: float = minf(ANCHO_VENTANA, disp.x)
	# Altura del contenido completo: mínimo de la ventana (con scroll ~0)
	# menos ese mínimo más el mínimo real de las 3 cards.
	var alto_min: float = _ventana.get_combined_minimum_size().y \
			- _scroll.get_combined_minimum_size().y + _container.get_combined_minimum_size().y
	var alto: float = clampf(alto_min, 0.0, disp.y)
	_ventana.custom_minimum_size = Vector2(ancho, 0)
	_ventana.size = Vector2(ancho, alto)
	_ventana.position = Vector2(float(m["left"]), float(m["top"])) + (disp - _ventana.size) * 0.5

# --- Flujo del panel ---------------------------------------------------------------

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
	# Header "SUBIDA DE LEVEL · N.x → N.y" y línea TU BUILD (S6).
	_titulo.text = tr("PANEL_LEVEL_TITULO") % [maxi(1, GameState.level - 1), GameState.level]
	_build.text = _text_build()
	_update_buttons()
	_generate_options()
	_show_cards()
	_ajustar_ventana()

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
	# Las cards nuevas cambian el alto del contenido: reencuadrar la ventana.
	_ajustar_ventana()

func _build_card(op: Dictionary) -> Control:
	var palette: Palette = GameState.PALETTE
	var type: String = op.get("type", "")
	var path: String = op.get("path", "")
	var data = load(path) # WeaponData o PassiveData según el type
	# Tarjeta compacta para el viewport vertical (180 px): dos rows —
	# icono+texts arriba, buttons centrados abajo.
	var card := PanelContainer.new()
	var column_card := VBoxContainer.new()
	column_card.add_theme_constant_override("separation", 2)
	card.add_child(column_card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	column_card.add_child(row)
	# Icono.
	var icono := TextureRect.new()
	icono.custom_minimum_size = Vector2(12, 12)
	icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var icon_path := str(data.icono)
	if icon_path != "" and ResourceLoader.exists(icon_path):
		icono.texture = load(icon_path)
	row.add_child(icono)
	# Textos: type de mejora + name + level.
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", 0)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(texts)
	var label_type := Label.new()
	label_type.text = _text_type(type, data)
	# Autowrap: el ancho mínimo de una Label es su text entero; con wrap el
	# contenido no obliga a ensanchar la ventana más allá del viewport.
	label_type.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label_type.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label_type.add_theme_font_size_override("font_size", 8)
	label_type.add_theme_color_override("font_color", \
			palette.amarillo if type == "evolucion" else palette.cian)
	texts.add_child(label_type)
	var label_name := Label.new()
	label_name.text = _name_op(type, data)
	label_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label_name.add_theme_font_size_override("font_size", 10)
	texts.add_child(label_name)
	# Flecha de level (S6): "N.2 → N.3" en mejoras y "NUEVO" en options
	# nuevas/evolución; va a la derecha del name.
	var arrow := Label.new()
	arrow.text = _text_flecha(type, data)
	arrow.add_theme_font_size_override("font_size", 8)
	arrow.add_theme_color_override("font_color", palette.amarillo)
	row.add_child(arrow)
	# S1 (T5): qué hace la mejora, con los números reales del recurso (los
	# genera WeaponData/PassiveData desde sus data; aquí solo se traduce).
	var label_desc := Label.new()
	label_desc.text = _text_descripcion(type, data)
	label_desc.add_theme_font_size_override("font_size", 8)
	label_desc.add_theme_color_override("font_color", palette.gris)
	label_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column_card.add_child(label_desc)
	# Botones: install y quarantine (row propia, centrada). Cuerpo 8 px y
	# separación 2: la row no debe exigir más ancho del que cabe en la
	# ventana de 168 px (el táctil >= 44 px lo garantizan los márgenes).
	var acciones := HBoxContainer.new()
	acciones.add_theme_constant_override("separation", 2)
	acciones.alignment = BoxContainer.ALIGNMENT_CENTER
	column_card.add_child(acciones)
	var button := Button.new()
	button.text = tr("BTN_INSTALL")
	button.add_theme_font_size_override("font_size", 8)
	button.pressed.connect(_choose.bind(op))
	acciones.add_child(button)
	var quarantine_button := Button.new()
	quarantine_button.text = tr("BTN_QUARANTINE")
	quarantine_button.add_theme_font_size_override("font_size", 8)
	quarantine_button.pressed.connect(_quarantine.bind(op))
	acciones.add_child(quarantine_button)
	return card

func _text_type(type: String, data) -> String:
	match type:
		"weapon":
			return tr("CARD_ARMA_NUEVA")
		"weapon_level":
			return "%s · %s" % [tr("CARD_ARMA_MEJORA"), \
					tr("CARD_LEVEL") % [int(data.max_level())]]
		"passive":
			return tr("CARD_PASIVO_NUEVO")
		"passive_level":
			return "%s · %s" % [tr("CARD_PASIVO_MEJORA"), tr("CARD_LEVEL") % [int(data.max_level)]]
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