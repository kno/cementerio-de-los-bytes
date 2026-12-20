extends CanvasLayer
## Panel "Actualización disponible" (Fase 2, S1): estética de ventana de
## sistema retro. Ofrece exactamente 3 opciones de mejora sorteadas de forma
## determinista (Sorteo), con tarjetas que entran escalonadas (Tween).
## Botones: Reintentar (nuevas 3 opciones), Poner en quarantine (excluye esa
## opción de los sorteos futuros de ESTA run) y Omitir (sube level sin
## mejora). El juego está pausado mientras el panel está abierto.
##
## Orientación vertical (180x320, bugfix cementerio-bugfix-orientacion S1/S4):
## la ventana se compacta (tarjetas en dos filas, iconos y fuentes pequeñas)
## y su tamaño se limita al viewport dentro de las zonas seguras; si el
## contenido no cupiera, las opciones hacen scroll. Nunca desborda la pantalla.

signal cerrado

const RETARSO_TARJETA := 0.09 # escalón entre tarjetas (Tween)
const ANCHO_VENTANA := 168.0 # ancho de la ventana (cabe en 180 px con margen)
## XP que otorga OMITIR (S6, mock: "OMITIR · +50 XP").
const OMITIR_XP := 50

var _fondo: ColorRect
var _ventana: PanelContainer
var _columna: VBoxContainer
var _titulo: Label
var _subtitulo: Label
var _build: Label
var _pie: Label
var _scroll: ScrollContainer
var _contenedor: VBoxContainer
var _boton_reintentar: Button
var _boton_omitir: Button
var _pendientes := 0
var _abierto := false
var _opciones: Array[Dictionary] = []
var _tween: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	visible = false
	GameState.level_up.connect(_on_level_up)
	_construir()

## Lo usa tools/check_project.gd para aceptar siempre la primera opción.
func aceptar_primera_para_prueba() -> void:
	if _abierto and not _opciones.is_empty():
		_elegir(_opciones[0])

func esta_abierto() -> bool:
	return _abierto

## Lo usa tools/check_project.gd: rectángulo de la ventana en coords del
## viewport (el CanvasLayer tiene transform identidad).
func rectangulo_panel() -> Rect2:
	return _ventana.get_global_rect()

func _on_level_up(_nivel: int) -> void:
	if _abierto:
		# Subida adicional mientras el panel ya está abierto: se encadena
		# (_pendientes) y se atenderá al close el panel actual.
		_pendientes += 1
	else:
		# Primera subida: abre el panel. No se cuenta como pendiente:
		# al aceptar, el panel debe cerrarse (un level = una elección).
		_abrir()

# --- Construcción de la ventana retro ------------------------------------------

func _construir() -> void:
	var palette: Palette = GameState.PALETTE
	# Fondo oscurecido que bloquea la entrada al juego.
	_fondo = ColorRect.new()
	_fondo.color = palette.fondo
	_fondo.modulate.a = 0.65
	_fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	_fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_fondo)
	# Ventana: tamaño ajustado por _ajustar_ventana() (encaja en el viewport
	# y queda centrada dentro de las zonas seguras; scroll si no cupiera).
	_ventana = PanelContainer.new()
	_ventana.custom_minimum_size = Vector2(ANCHO_VENTANA, 0)
	add_child(_ventana)
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 3)
	_ventana.add_child(columna)
	_columna = columna
	_titulo = Label.new()
	_titulo.text = tr("PANEL_TITLE")
	_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Autowrap: la cabecera "SUBIDA DE LEVEL · N.x → N.y" es larga y la
	# ventana no puede exigir más ancho del que cabe en 180 px (S6).
	_titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_titulo.add_theme_font_size_override("font_size", 12)
	_titulo.add_theme_color_override("font_color", palette.cian)
	columna.add_child(_titulo)
	_subtitulo = Label.new()
	_subtitulo.text = tr("PANEL_SUBTITLE")
	_subtitulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitulo.add_theme_font_size_override("font_size", 9)
	_subtitulo.add_theme_color_override("font_color", palette.gris)
	columna.add_child(_subtitulo)
	# Línea TU BUILD con el arsenal actual (S6); se rellena en _abrir().
	_build = Label.new()
	_build.text = tr("PANEL_BUILD")
	_build.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_build.add_theme_font_size_override("font_size", 8)
	_build.add_theme_color_override("font_color", palette.gris)
	_build.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	columna.add_child(_build)
	# Las opciones van en un ScrollContainer: si la ventana se viera limitada
	# por el viewport, las tarjetas siguen accesibles con scroll vertical.
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columna.add_child(_scroll)
	_contenedor = VBoxContainer.new()
	_contenedor.add_theme_constant_override("separation", 2)
	_contenedor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_contenedor)
	# Pie "TOCA UNA MEJORA PARA INSTALARLA" (S6).
	_pie = Label.new()
	_pie.text = tr("PANEL_PIE")
	_pie.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pie.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pie.add_theme_font_size_override("font_size", 8)
	_pie.add_theme_color_override("font_color", palette.gris)
	columna.add_child(_pie)
	var pie := HBoxContainer.new()
	pie.add_theme_constant_override("separation", 4)
	pie.alignment = BoxContainer.ALIGNMENT_CENTER
	columna.add_child(pie)
	# Cuerpo 8 px: "REINTENTAR (n)" + "OMITIR · +50 XP" deben caber lado a
	# lado en la ventana de 168 px sin exigir más ancho del viewport (S6).
	# El tamaño táctil (>= 44 px) lo garantizan los márgenes del theme.
	_boton_reintentar = Button.new()
	_boton_reintentar.text = tr("BTN_RETRY")
	_boton_reintentar.add_theme_font_size_override("font_size", 8)
	_boton_reintentar.pressed.connect(_reintentar)
	pie.add_child(_boton_reintentar)
	_boton_omitir = Button.new()
	_boton_omitir.text = tr("BTN_SKIP_XP")
	_boton_omitir.add_theme_font_size_override("font_size", 8)
	_boton_omitir.pressed.connect(_omitir)
	pie.add_child(_boton_omitir)
	get_viewport().size_changed.connect(_ajustar_ventana)
	# Reencuadre por frame mientras el panel está abierto: los mínimos de las
	# etiquetas con autowrap solo son correctos después del primer layout
	# (antes de ese layout la ventana se encogía a mínimos obsoletos y
	# desbordaba el viewport; bugfound al alargar cabecera/pie de S6).
	get_tree().process_frame.connect(_reajustar_si_abierto)

func _reajustar_si_abierto() -> void:
	if _abierto and _ventana != null:
		_ajustar_ventana()

## Ajusta la ventana al viewport (dentro de las zonas seguras) y la centra.
## Si el contenido supera la altura disponible, la ventana queda limitada y
## el ScrollContainer de opciones asume el desborde con scroll.
func _ajustar_ventana() -> void:
	if _ventana == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var m: Dictionary = UIManager.get_safe_margins()
	var disp: Vector2 = vp - Vector2(float(m["left"]) + float(m["right"]), \
			float(m["top"]) + float(m["bottom"]))
	var ancho: float = minf(ANCHO_VENTANA, disp.x)
	# Altura del contenido completo: mínimo de la ventana (con scroll ~0)
	# menos ese mínimo más el mínimo real de las 3 tarjetas.
	var alto_min: float = _ventana.get_combined_minimum_size().y \
			- _scroll.get_combined_minimum_size().y + _contenedor.get_combined_minimum_size().y
	var alto: float = clampf(alto_min, 0.0, disp.y)
	_ventana.custom_minimum_size = Vector2(ancho, 0)
	_ventana.size = Vector2(ancho, alto)
	_ventana.position = Vector2(float(m["left"]), float(m["top"])) + (disp - _ventana.size) * 0.5

# --- Flujo del panel ---------------------------------------------------------------

func _abrir() -> void:
	# Bugfix cementerio S1: el soltado del toque/ratón que ocurre mientras el
	# juego está pausado no llega al joystick (nodo pausable), así que la
	# última dirección quedaba pegada y el player seguía avanzando al
	# reanudar. Se resetea aquí (idempotente): hacer un toque nuevo exige
	# volver a tocar tras close el panel.
	var joystick := get_tree().get_first_node_in_group("touch_joystick")
	if joystick != null and joystick.has_method("reiniciar"):
		joystick.call("reiniciar")
	# Garantía (T5, S2): nunca hay más de una ventana visible; si ya hay una
	# abierta, la subida se encadena y se atenderá al close la actual.
	if _abierto:
		_pendientes += 1
		return
	_abierto = true
	GameState.open_panel_nivel()
	visible = true
	# Cabecera "SUBIDA DE LEVEL · N.x → N.y" y línea TU BUILD (S6).
	_titulo.text = tr("PANEL_LEVEL_TITULO") % [maxi(1, GameState.level - 1), GameState.level]
	_build.text = _texto_build()
	_actualizar_botones()
	_generar_opciones()
	_mostrar_tarjetas()
	_ajustar_ventana()

## Línea "TU BUILD" con el arsenal actual (weapons y passives con su level).
func _texto_build() -> String:
	var partes: Array[String] = []
	var arsenal := get_tree().get_first_node_in_group("arsenal")
	if arsenal != null:
		for a in arsenal.weapons:
			partes.append("%s N.%d" % [str(a.data.nombre), int(a.level)])
		for p in arsenal.passives:
			partes.append("%s N.%d" % [tr(str(p.data.nombre_clave)), int(p.level)])
	if partes.is_empty():
		return tr("PANEL_BUILD")
	return "%s   %s" % [tr("PANEL_BUILD"), "  ".join(partes)]

## Botones del pie: REINTENTAR muestra el nº de reintentos usados (S6).
func _actualizar_botones() -> void:
	_boton_reintentar.text = "%s (%d)" % [tr("BTN_RETRY"), GameState.reintentos]
	_boton_omitir.text = tr("BTN_SKIP_XP")

func _generar_opciones() -> void:
	_opciones.clear()
	var arsenal := get_tree().get_first_node_in_group("arsenal")
	if arsenal == null:
		return
	var evo = arsenal.evolucion_lista()
	var todas_armas: Array = []
	for ruta in ArsenalRutas.BASE:
		todas_armas.append(ruta)
	var todos_pasivos: Array = []
	for ruta in ArsenalRutas.TODOS:
		todos_pasivos.append(ruta)
	_opciones = Sorteo.generate({
		"semilla": GameState.semilla,
		"reintentos": GameState.reintentos,
		"weapons": arsenal.weapons_resumen(),
		"passives": arsenal.passives_resumen(),
		"quarantine": GameState.quarantine,
		"evolucion": evo.resource_path if evo != null else "",
		"max_armas": Arsenal.MAX_ARMAS,
		"max_pasivos": Arsenal.MAX_PASIVOS,
		"todas_armas": todas_armas,
		"todos_pasivos": todos_pasivos,
	})

func _mostrar_tarjetas() -> void:
	# S2 (T5): las tarjetas viejas se retiran YA — remove_child las saca del
	# árbol en el acto (queue_free solo libera la memoria al final de frame,
	# y dejaba una frame con tarjetas viejas y nuevas a la vez).
	if _tween and _tween.is_valid():
		_tween.kill()
	for h in _contenedor.get_children():
		_contenedor.remove_child(h)
		h.queue_free()
	_tween = create_tween()
	for i in _opciones.size():
		var tarjeta := _construir_tarjeta(_opciones[i])
		_contenedor.add_child(tarjeta)
		# Entrada escalonada: solo fundido (modulate:a). El tween de position:y
		# se eliminó: el VBoxContainer fuerza su layout y peleaba con el tween
		# (tarjetas solapadas/parpadeantes). El layout nunca se mueve.
		tarjeta.modulate.a = 0.0
		_tween.tween_interval(i * RETARSO_TARJETA)
		_tween.tween_property(tarjeta, "modulate:a", 1.0, 0.12)
	# Las tarjetas nuevas cambian el alto del contenido: reencuadrar la ventana.
	_ajustar_ventana()

func _construir_tarjeta(op: Dictionary) -> Control:
	var palette: Palette = GameState.PALETTE
	var tipo: String = op.get("tipo", "")
	var ruta: String = op.get("ruta", "")
	var data = load(ruta) # WeaponData o PassiveData según el tipo
	# Tarjeta compacta para el viewport vertical (180 px): dos filas —
	# icono+textos arriba, botones centrados abajo.
	var tarjeta := PanelContainer.new()
	var columna_tarjeta := VBoxContainer.new()
	columna_tarjeta.add_theme_constant_override("separation", 2)
	tarjeta.add_child(columna_tarjeta)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 4)
	columna_tarjeta.add_child(fila)
	# Icono.
	var icono := TextureRect.new()
	icono.custom_minimum_size = Vector2(12, 12)
	icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var ruta_icono := str(data.icono)
	if ruta_icono != "" and ResourceLoader.exists(ruta_icono):
		icono.texture = load(ruta_icono)
	fila.add_child(icono)
	# Textos: tipo de mejora + nombre + level.
	var textos := VBoxContainer.new()
	textos.add_theme_constant_override("separation", 0)
	textos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(textos)
	var etiqueta_tipo := Label.new()
	etiqueta_tipo.text = _texto_tipo(tipo, data)
	# Autowrap: el ancho mínimo de una Label es su texto entero; con wrap el
	# contenido no obliga a ensanchar la ventana más allá del viewport.
	etiqueta_tipo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	etiqueta_tipo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	etiqueta_tipo.add_theme_font_size_override("font_size", 8)
	etiqueta_tipo.add_theme_color_override("font_color", \
			palette.amarillo if tipo == "evolucion" else palette.cian)
	textos.add_child(etiqueta_tipo)
	var etiqueta_nombre := Label.new()
	etiqueta_nombre.text = _nombre_op(tipo, data)
	etiqueta_nombre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	etiqueta_nombre.add_theme_font_size_override("font_size", 10)
	textos.add_child(etiqueta_nombre)
	# Flecha de level (S6): "N.2 → N.3" en mejoras y "NUEVO" en opciones
	# nuevas/evolución; va a la derecha del nombre.
	var flecha := Label.new()
	flecha.text = _texto_flecha(tipo, data)
	flecha.add_theme_font_size_override("font_size", 8)
	flecha.add_theme_color_override("font_color", palette.amarillo)
	fila.add_child(flecha)
	# S1 (T5): qué hace la mejora, con los números reales del recurso (los
	# genera WeaponData/PassiveData desde sus datos; aquí solo se traduce).
	var etiqueta_desc := Label.new()
	etiqueta_desc.text = _texto_descripcion(tipo, data)
	etiqueta_desc.add_theme_font_size_override("font_size", 8)
	etiqueta_desc.add_theme_color_override("font_color", palette.gris)
	etiqueta_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	columna_tarjeta.add_child(etiqueta_desc)
	# Botones: install y quarantine (fila propia, centrada). Cuerpo 8 px y
	# separación 2: la fila no debe exigir más ancho del que cabe en la
	# ventana de 168 px (el táctil >= 44 px lo garantizan los márgenes).
	var acciones := HBoxContainer.new()
	acciones.add_theme_constant_override("separation", 2)
	acciones.alignment = BoxContainer.ALIGNMENT_CENTER
	columna_tarjeta.add_child(acciones)
	var boton := Button.new()
	boton.text = tr("BTN_INSTALL")
	boton.add_theme_font_size_override("font_size", 8)
	boton.pressed.connect(_elegir.bind(op))
	acciones.add_child(boton)
	var boton_cuarentena := Button.new()
	boton_cuarentena.text = tr("BTN_QUARANTINE")
	boton_cuarentena.add_theme_font_size_override("font_size", 8)
	boton_cuarentena.pressed.connect(_cuarentena.bind(op))
	acciones.add_child(boton_cuarentena)
	return tarjeta

func _texto_tipo(tipo: String, data) -> String:
	match tipo:
		"weapon":
			return tr("CARD_ARMA_NUEVA")
		"weapon_level":
			return "%s · %s" % [tr("CARD_ARMA_MEJORA"), \
					tr("CARD_LEVEL") % [int(data.max_level())]]
		"passive":
			return tr("CARD_PASIVO_NUEVO")
		"passive_nivel":
			return "%s · %s" % [tr("CARD_PASIVO_MEJORA"), tr("CARD_LEVEL") % [int(data.max_level)]]
		"evolucion":
			return tr("CARD_EVOLUCION")
	return tipo

func _nombre_op(tipo: String, data) -> String:
	if tipo == "weapon_level":
		# Nombre del próximo level (el arsenal aún no lo ha subido).
		return data.nombre_para_nivel(_nivel_siguiente_arma(data))
	if tipo == "passive":
		return tr(str(data.nombre_clave))
	if tipo == "passive_nivel":
		return tr(str(data.nombre_clave))
	return str(data.nombre)

func _nivel_siguiente_arma(data) -> int:
	var arsenal := get_tree().get_first_node_in_group("arsenal")
	if arsenal != null:
		for a in arsenal.weapons:
			if a.data == data:
				return int(a.level) + 1
	return 2

func _nivel_actual_pasivo(data) -> int:
	var arsenal := get_tree().get_first_node_in_group("arsenal")
	if arsenal != null:
		for p in arsenal.passives:
			if p.data == data:
				return int(p.level)
	return 1

func _nivel_actual_arma(data) -> int:
	var arsenal := get_tree().get_first_node_in_group("arsenal")
	if arsenal != null:
		for a in arsenal.weapons:
			if a.data == data:
				return int(a.level)
	return 1

## Flecha de la tarjeta (S6): salto actual → siguiente en mejoras; NUEVO en
## opciones nuevas y evoluciones.
func _texto_flecha(tipo: String, data) -> String:
	match tipo:
		"weapon_level":
			return "N.%d → N.%d" % [_nivel_actual_arma(data), _nivel_siguiente_arma(data)]
		"passive_nivel":
			var actual := _nivel_actual_pasivo(data)
			return "N.%d → N.%d" % [actual, actual + 1]
	return tr("CARD_NUEVO")

## Descripción de la tarjeta según el tipo de opción (levels reales del
## arsenal para show el salto actual → siguiente en las mejoras).
func _texto_descripcion(tipo: String, data) -> String:
	match tipo:
		"weapon":
			return str(data.descripcion(1))
		"weapon_level":
			var siguiente := _nivel_siguiente_arma(data)
			return str(data.descripcion(siguiente - 1, siguiente))
		"passive":
			return str(data.descripcion(1))
		"passive_nivel":
			var actual := _nivel_actual_pasivo(data)
			return str(data.descripcion(actual, actual + 1))
		"evolucion":
			return str(data.descripcion(1))
	return ""

# --- Acciones ------------------------------------------------------------------------

func _elegir(op: Dictionary) -> void:
	var arsenal := get_tree().get_first_node_in_group("arsenal")
	if arsenal == null:
		_cerrar()
		return
	var tipo: String = op.get("tipo", "")
	var data = load(op.get("ruta", ""))
	match tipo:
		"weapon":
			arsenal.add_arma(data)
		"weapon_level":
			arsenal.subir_arma(data)
		"passive":
			arsenal.add_pasivo(data)
		"passive_nivel":
			arsenal.subir_pasivo(data)
		"evolucion":
			arsenal.apply_evolucion(data)
			AudioManager.play_sfx("evoluciona", 5)
	if tipo != "evolucion":
		AudioManager.play_sfx("confirm", 4)
	_cerrar()

func _cuarentena(op: Dictionary) -> void:
	var id := str(op.get("id", ""))
	if id != "" and not GameState.quarantine.has(id):
		GameState.quarantine.append(id)
	GameState.reintentos += 1
	AudioManager.play_sfx("click", 3)
	_actualizar_botones()
	_generar_opciones()
	_mostrar_tarjetas()

func _reintentar() -> void:
	GameState.reintentos += 1
	AudioManager.play_sfx("click", 3)
	_actualizar_botones()
	_generar_opciones()
	_mostrar_tarjetas()

## Omitir (S6): cierra el panel sin mejora y otorga +50 XP reales. Si el XP
## provoca otra subida, el level se atiende como subida encadenada.
func _omitir() -> void:
	AudioManager.play_sfx("click", 3)
	_cerrar()
	GameState.gain_xp(OMITIR_XP)

func _cerrar() -> void:
	_abierto = false
	visible = false
	cerrado.emit()
	GameState.close_panel_nivel()
	if _pendientes > 0:
		# Subidas de level encadenadas mientras el panel estaba abierto.
		_pendientes -= 1
		_abrir()