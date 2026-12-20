extends CanvasLayer
## HUD — UI Kit v2 "SENTINEL.EXE" (T2, S5, mock página 2): filas de estado
## (TIME mm:ss, KILLS, SCAN %, DEF: /SECTOR-7), HEALTH x/y y XP N.x e
## INFECTIÓN % con bars segmentadas del kit (12 px segmento / 3 px hueco),
## bar de boss/miniboss, ranuras de weapon/passive con level (N.2, N.1,
## VACÍO) y nombre. Todos los textos vía tr() y dentro de las zonas seguras
## (notch). Los números de daño usan los colores del kit (damage_numbers).

var _barra_vida: Control
var _barra_xp: Control
var _barra_infeccion: Control
var _etiqueta_tiempo: Label
var _etiqueta_def: Label
var _etiqueta_escaneo: Label
var _etiqueta_bajas: Label
var _etiqueta_vida: Label
var _etiqueta_xp: Label
var _etiqueta_infeccion: Label
var _etiqueta_resultado: Label
var _aviso: Label
var _fila_armas: HBoxContainer
var _fila_pasivos: HBoxContainer
var _fila_boss: HBoxContainer
var _etiqueta_boss: Label
var _barra_boss: ProgressBar
var _player: Node2D
var _arsenal: Node
var _aviso_t := 0.0
## Jefe/miniboss activo (bar superior): nodo + si se actualiza por señal.
var _boss_nodo: Node = null
var _boss_por_senal := false
## Aviso de infección alta (S5): sfx una vez al cruzar el umbral (histéresis
## en 60 para no repetirlo mientras kill y sube).
var _infeccion_alertada := false

func _ready() -> void:
	_barra_vida = %BarraVida
	_barra_xp = %BarraXP
	_barra_infeccion = %BarraInfeccion
	_etiqueta_tiempo = %EtiquetaTiempo
	_etiqueta_def = %EtiquetaDef
	_etiqueta_escaneo = %EtiquetaEscaneo
	_etiqueta_bajas = %EtiquetaBajas
	_etiqueta_vida = %EtiquetaVida
	_etiqueta_xp = %EtiquetaXP
	_etiqueta_infeccion = %EtiquetaInfeccion
	_etiqueta_resultado = %Resultado
	_aviso = %Aviso
	_fila_armas = %FilaArmas
	_fila_pasivos = %FilaPasivos
	_fila_boss = %FilaBoss
	_etiqueta_boss = %EtiquetaBoss
	_barra_boss = %BarraBoss
	_barra_boss.max_value = 100.0
	_barra_boss.show_percentage = false
	# Colores de las bars segmentadas según el significado del kit (S1: un
	# color por significado; los fija la paleta, no la escena).
	var palette: Palette = GameState.PALETTE
	(_barra_vida as BarraSegmentada).color_relleno = palette.verde
	(_barra_xp as BarraSegmentada).color_relleno = palette.amarillo
	(_barra_infeccion as BarraSegmentada).color_relleno = palette.magenta
	_etiqueta_def.text = tr("HUD_DEF")
	_etiqueta_resultado.visible = false
	_aviso.visible = false
	# HUD dentro de zonas seguras (márgenes de notch/bars).
	UIManager.apply_safe_area($Margen)
	_player = get_tree().get_first_node_in_group("player")
	GameState.level_up.connect(_on_level_up)
	# El HUD solo existe durante la run (JUGANDO/PAUSA); se oculta en
	# MENÚ/FIN para que sus bars no se dibujen encima de los menús.
	GameState.state_changed.connect(_on_state_changed)
	_aplicar_visibilidad_por_estado()
	_conectar_arsenal()

## Visibilidad por estado: el HUD solo se ve durante la run. En MENÚ,
## selección de stage y results queda oculto (bugfix pantalla de inicio
## web: sus bars se superponían a los textos del menú). Con el panel de
## level abierto (PAUSA) el HUD sigue visible debajo del panel.
func _on_state_changed(_nuevo: int) -> void:
	_aplicar_visibilidad_por_estado()

func _aplicar_visibilidad_por_estado() -> void:
	visible = GameState.hud_debe_verse()

func _conectar_arsenal() -> void:
	_arsenal = get_tree().get_first_node_in_group("arsenal")
	if _arsenal != null:
		_arsenal.arsenal_cambiado.connect(_refrescar_equipamiento)
		_refrescar_equipamiento()

## Rehace las ranuras de weapons y passives (sólo al cambiar el arsenal):
## icono + nombre + level (N.2, N.1...); si quedan huecos libres se añade
## una ranura VACÍA (mock S5: "N.2  N.1  VACÍO").
func _refrescar_equipamiento() -> void:
	if _arsenal == null or _fila_armas == null:
		return
	for h in _fila_armas.get_children():
		h.queue_free()
	for h in _fila_pasivos.get_children():
		h.queue_free()
	for a in _arsenal.weapons:
		var a_dict: Dictionary = a
		_fila_armas.add_child(_ranura(str(a_dict["data"].icono), \
				"%s N.%d" % [str(a_dict["data"].nombre), int(a_dict["level"])]))
	for p in _arsenal.passives:
		var p_dict: Dictionary = p
		_fila_pasivos.add_child(_ranura(str(p_dict["data"].icono), \
				"%s N.%d" % [tr(str(p_dict["data"].nombre_clave)), int(p_dict["level"])]))
	if _arsenal.weapons.size() < Arsenal.MAX_ARMAS:
		_fila_armas.add_child(_ranura_vacia())
	if _arsenal.passives.size() < Arsenal.MAX_PASIVOS:
		_fila_pasivos.add_child(_ranura_vacia())

## Ranura de equipamiento: icono + texto (nombre y level) a 8 px.
func _ranura(ruta_icono: String, texto: String) -> Control:
	var caja := HBoxContainer.new()
	caja.add_theme_constant_override("separation", 1)
	var icono := TextureRect.new()
	icono.custom_minimum_size = Vector2(12, 12)
	icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ruta_icono != "" and ResourceLoader.exists(ruta_icono):
		icono.texture = load(ruta_icono)
	caja.add_child(icono)
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.add_theme_font_size_override("font_size", 8)
	caja.add_child(etiqueta)
	return caja

## Ranura libre: hueco VACÍA del arsenal (nombre atenuado, sin icono).
func _ranura_vacia() -> Control:
	var etiqueta := Label.new()
	etiqueta.text = tr("HUD_EMPTY")
	etiqueta.add_theme_font_size_override("font_size", 8)
	etiqueta.add_theme_color_override("font_color", GameState.PALETTE.linea)
	return etiqueta

func _on_level_up(_nivel: int) -> void:
	AudioManager.play_sfx("level_up", 5)
	_aviso.text = tr("LEVEL_UP")
	_aviso.visible = true
	_aviso_t = 1.6
	UIManager.vibrate(80)

func _process(delta: float) -> void:
	if _arsenal == null:
		_conectar_arsenal() # el arsenal puede unirse al grupo después del HUD
	if _aviso_t > 0.0:
		_aviso_t -= delta
		if _aviso_t <= 0.0:
			_aviso.visible = false
	if _boss_nodo != null and not is_instance_valid(_boss_nodo):
		hide_boss() # el nodo murió y fue liberado por fuera
	elif _boss_nodo != null and not _boss_por_senal:
		# Miniboss sin señal health_changed: seguimiento por sondeo.
		_actualizar_boss(float(_boss_nodo.get("health")) / maxf(1.0, float(_boss_nodo.get("max_health"))) * 100.0)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
	if _player != null:
		_barra_vida.set_propcion(_player.health / maxf(1.0, _player.max_health))
		_etiqueta_vida.text = "%s %d/%d" % [tr("HUD_HEALTH"), \
				int(round(_player.health)), int(round(_player.max_health))]
	# XP N.x + bar segmentada (S5).
	_barra_xp.set_propcion(float(GameState.xp) / float(maxi(1, GameState.xp_necesaria())))
	_etiqueta_xp.text = "%s N.%d" % [tr("HUD_XP"), GameState.level]
	# Estado de la run (S5): TIME mm:ss, KILLS, SCAN %, DEF.
	_etiqueta_tiempo.text = "%s %02d:%02d" % [tr("HUD_TIME"), \
			int(GameState.tiempo / 60.0), int(GameState.tiempo) % 60]
	_etiqueta_bajas.text = "%s %04d" % [tr("HUD_KILLS"), GameState.kills]
	_etiqueta_escaneo.text = "%s %d%%" % [tr("HUD_SCAN"), int(round(GameState.progreso_escaneo() * 100.0))]
	# Nivel de infección (T8, S5): bar segmentada propia + color magenta
	# del kit (además de la longitud, legible sin depender solo del color).
	_barra_infeccion.set_propcion(GameState.infection / 100.0)
	(_barra_infeccion as BarraSegmentada).color_relleno = _color_infeccion(GameState.infection)
	_etiqueta_infeccion.text = "%s %d%%" % [tr("HUD_INFECTION"), int(GameState.infection)]
	if GameState.infection >= 70.0 and not _infeccion_alertada:
		_infeccion_alertada = true
		AudioManager.play_sfx("infection", 4)
	elif GameState.infection < 60.0:
		_infeccion_alertada = false

## Color de la bar de infección según el level (UI Kit v2, S1: INFECTIÓN es
## magenta; un significado por color, así que el tramo no cambia el color).
func _color_infeccion(_valor: float) -> Color:
	return GameState.PALETTE.magenta

## Aviso de evento guionizado (T8, S3): subtítulo accesible reutilizando la
## etiqueta Aviso del HUD (la misma de "¡Subida de level!").
func show_aviso_evento(clave: String) -> void:
	_aviso.text = tr("EVENTO_" + str(clave).to_upper())
	_aviso.visible = true
	_aviso_t = 3.0

## Barra de boss/miniboss (T7, S8): `nombre` ya viene traducido; el rótulo de
## élite se antepone si el nodo es élite. El boss Kernel Corrupto actualiza
## por su señal health_changed; los minibosses, por sondeo en _process.
func show_boss(nombre: String, nodo: Node) -> void:
	if nodo == null:
		return
	_boss_nodo = nodo
	_boss_por_senal = nodo.has_signal("health_changed")
	var prefijo := tr("ENEMY_ELITE") + " · " if bool(nodo.get("es_elite")) else ""
	_etiqueta_boss.text = prefijo + nombre
	_fila_boss.visible = true
	if _boss_por_senal:
		if not nodo.is_connected("health_changed", _on_boss_vida):
			nodo.connect("health_changed", _on_boss_vida)
		_actualizar_boss(float(nodo.get("health")) / maxf(1.0, float(nodo.get("max_health"))) * 100.0)
	else:
		_actualizar_boss(100.0)

func hide_boss() -> void:
	_boss_nodo = null
	_boss_por_senal = false
	_fila_boss.visible = false

func _on_boss_vida(health: float, max_health: float) -> void:
	_actualizar_boss(health / maxf(1.0, max_health) * 100.0)

func _actualizar_boss(por_ciento: float) -> void:
	_barra_boss.value = clampf(por_ciento, 0.0, 100.0)

## Resultado básico: mensaje central (la pantalla completa es fase 3).
func show_resultado(gano: bool) -> void:
	var palette: Palette = GameState.PALETTE
	_etiqueta_resultado.text = tr("RESULT_WIN") if gano else tr("GAME_OVER")
	_etiqueta_resultado.add_theme_color_override("font_color", palette.verde if gano else palette.rojo)
	_etiqueta_resultado.visible = true