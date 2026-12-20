extends CanvasLayer
## HUD — UI Kit v2 "SENTINEL.EXE" (T2, S5, mock página 2): rows de estado
## (TIME mm:ss, KILLS, SCAN %, DEF: /SECTOR-7), HEALTH x/y y XP N.x e
## INFECTIÓN % con bars segmentadas del kit (12 px segmento / 3 px hueco),
## bar de boss/miniboss, ranuras de weapon/passive con level (N.2, N.1,
## VACÍO) y name. Todos los texts vía tr() y dentro de las zonas seguras
## (notch). Los números de daño usan los colores del kit (damage_numbers).

var _bar_health: Control
var _bar_xp: Control
var _bar_infection: Control
var _label_time: Label
var _label_def: Label
var _label_scan: Label
var _label_kills: Label
var _label_health: Label
var _label_xp: Label
var _label_infection: Label
var _label_result: Label
var _notice: Label
var _row_weapons: HBoxContainer
var _row_passives: HBoxContainer
var _row_boss: HBoxContainer
var _label_boss: Label
var _bar_boss: ProgressBar
var _player: Node2D
var _arsenal: Node
var _notice_t := 0.0
## Jefe/miniboss active (bar superior): node + si se actualiza por señal.
var _boss_node: Node = null
var _boss_por_senal := false
## Notice de infección alta (S5): sfx una vez al cruzar el umbral (histéresis
## en 60 para no repetirlo mientras kill y sube).
var _infection_alertada := false

func _ready() -> void:
	_bar_health = %HealthBar
	_bar_xp = %XPBar
	_bar_infection = %InfectionBar
	_label_time = %TimeLabel
	_label_def = %DefLabel
	_label_scan = %ScanLabel
	_label_kills = %KillsLabel
	_label_health = %HealthLabel
	_label_xp = %XPLabel
	_label_infection = %InfectionLabel
	_label_result = %Result
	_notice = %Notice
	_row_weapons = %WeaponsRow
	_row_passives = %PassivesRow
	_row_boss = %BossRow
	_label_boss = %BossLabel
	_bar_boss = %BossBar
	_bar_boss.max_value = 100.0
	_bar_boss.show_percentage = false
	# Colores de las bars segmentadas según el significado del kit (S1: un
	# color por significado; los fija la paleta, no la escena).
	var palette: Palette = GameState.PALETTE
	(_bar_health as BarraSegmentada).color_relleno = palette.verde
	(_bar_xp as BarraSegmentada).color_relleno = palette.amarillo
	(_bar_infection as BarraSegmentada).color_relleno = palette.magenta
	_label_def.text = tr("HUD_DEF")
	_label_result.visible = false
	_notice.visible = false
	# HUD dentro de zonas seguras (márgenes de notch/bars).
	UIManager.apply_safe_area($Margen)
	_player = get_tree().get_first_node_in_group("player")
	GameState.level_up.connect(_on_level_up)
	# El HUD solo existe durante la run (JUGANDO/PAUSA); se oculta en
	# MENÚ/FIN para que sus bars no se dibujen encima de los menús.
	GameState.state_changed.connect(_on_state_changed)
	_apply_visibilidad_por_estado()
	_conectar_arsenal()

## Visibilidad por estado: el HUD solo se ve durante la run. En MENÚ,
## selección de stage y results queda hidden (bugfix pantalla de inicio
## web: sus bars se superponían a los texts del menú). Con el panel de
## level abierto (PAUSA) el HUD sigue visible debajo del panel.
func _on_state_changed(_nuevo: int) -> void:
	_apply_visibilidad_por_estado()

func _apply_visibilidad_por_estado() -> void:
	visible = GameState.hud_debe_verse()

func _conectar_arsenal() -> void:
	_arsenal = get_tree().get_first_node_in_group("arsenal")
	if _arsenal != null:
		_arsenal.arsenal_cambiado.connect(_refresh_equipment)
		_refresh_equipment()

## Rehace las ranuras de weapons y passives (sólo al cambiar el arsenal):
## icono + name + level (N.2, N.1...); si quedan huecos libres se añade
## una ranura VACÍA (mock S5: "N.2  N.1  VACÍO").
func _refresh_equipment() -> void:
	if _arsenal == null or _row_weapons == null:
		return
	for h in _row_weapons.get_children():
		h.queue_free()
	for h in _row_passives.get_children():
		h.queue_free()
	for a in _arsenal.weapons:
		var a_dict: Dictionary = a
		_row_weapons.add_child(_ranura(str(a_dict["data"].icono), \
				"%s N.%d" % [str(a_dict["data"].name), int(a_dict["level"])]))
	for p in _arsenal.passives:
		var p_dict: Dictionary = p
		_row_passives.add_child(_ranura(str(p_dict["data"].icono), \
				"%s N.%d" % [tr(str(p_dict["data"].name_clave)), int(p_dict["level"])]))
	if _arsenal.weapons.size() < Arsenal.MAX_ARMAS:
		_row_weapons.add_child(_ranura_vacia())
	if _arsenal.passives.size() < Arsenal.MAX_PASIVOS:
		_row_passives.add_child(_ranura_vacia())

## Ranura de equipamiento: icono + text (name y level) a 8 px.
func _ranura(icon_path: String, text: String) -> Control:
	var caja := HBoxContainer.new()
	caja.add_theme_constant_override("separation", 1)
	var icono := TextureRect.new()
	icono.custom_minimum_size = Vector2(12, 12)
	icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if icon_path != "" and ResourceLoader.exists(icon_path):
		icono.texture = load(icon_path)
	caja.add_child(icono)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 8)
	caja.add_child(label)
	return caja

## Ranura libre: hueco VACÍA del arsenal (name atenuado, sin icono).
func _ranura_vacia() -> Control:
	var label := Label.new()
	label.text = tr("HUD_EMPTY")
	label.add_theme_font_size_override("font_size", 8)
	label.add_theme_color_override("font_color", GameState.PALETTE.linea)
	return label

func _on_level_up(_level: int) -> void:
	AudioManager.play_sfx("level_up", 5)
	_notice.text = tr("LEVEL_UP")
	_notice.visible = true
	_notice_t = 1.6
	UIManager.vibrate(80)

func _process(delta: float) -> void:
	if _arsenal == null:
		_conectar_arsenal() # el arsenal puede unirse al grupo después del HUD
	if _notice_t > 0.0:
		_notice_t -= delta
		if _notice_t <= 0.0:
			_notice.visible = false
	if _boss_node != null and not is_instance_valid(_boss_node):
		hide_boss() # el node murió y fue liberado por fuera
	elif _boss_node != null and not _boss_por_senal:
		# Miniboss sin señal health_changed: seguimiento por sondeo.
		_update_boss(float(_boss_node.get("health")) / maxf(1.0, float(_boss_node.get("max_health"))) * 100.0)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
	if _player != null:
		_bar_health.set_proption(_player.health / maxf(1.0, _player.max_health))
		_label_health.text = "%s %d/%d" % [tr("HUD_HEALTH"), \
				int(round(_player.health)), int(round(_player.max_health))]
	# XP N.x + bar segmentada (S5).
	_bar_xp.set_proption(float(GameState.xp) / float(maxi(1, GameState.xp_necesaria())))
	_label_xp.text = "%s N.%d" % [tr("HUD_XP"), GameState.level]
	# Estado de la run (S5): TIME mm:ss, KILLS, SCAN %, DEF.
	_label_time.text = "%s %02d:%02d" % [tr("HUD_TIME"), \
			int(GameState.time / 60.0), int(GameState.time) % 60]
	_label_kills.text = "%s %04d" % [tr("HUD_KILLS"), GameState.kills]
	_label_scan.text = "%s %d%%" % [tr("HUD_SCAN"), int(round(GameState.progress_scan() * 100.0))]
	# Nivel de infección (T8, S5): bar segmentada propia + color magenta
	# del kit (además de la longitud, legible sin depender solo del color).
	_bar_infection.set_proption(GameState.infection / 100.0)
	(_bar_infection as BarraSegmentada).color_relleno = _color_infection(GameState.infection)
	_label_infection.text = "%s %d%%" % [tr("HUD_INFECTION"), int(GameState.infection)]
	if GameState.infection >= 70.0 and not _infection_alertada:
		_infection_alertada = true
		AudioManager.play_sfx("infection", 4)
	elif GameState.infection < 60.0:
		_infection_alertada = false

## Color de la bar de infección según el level (UI Kit v2, S1: INFECTIÓN es
## magenta; un significado por color, así que el tramo no cambia el color).
func _color_infection(_valor: float) -> Color:
	return GameState.PALETTE.magenta

## Notice de event guionizado (T8, S3): subtítulo accesible reutilizando la
## label Notice del HUD (la misma de "¡Subida de level!").
func display_event_notice(clave: String) -> void:
	_notice.text = tr("EVENTO_" + str(clave).to_upper())
	_notice.visible = true
	_notice_t = 3.0

## Barra de boss/miniboss (T7, S8): `name` ya viene traducido; el rótulo de
## élite se antepone si el node es élite. El boss Kernel Corrupto actualiza
## por su señal health_changed; los minibosses, por sondeo en _process.
func show_boss(name: String, node: Node) -> void:
	if node == null:
		return
	_boss_node = node
	_boss_por_senal = node.has_signal("health_changed")
	var prefijo := tr("ENEMY_ELITE") + " · " if bool(node.get("es_elite")) else ""
	_label_boss.text = prefijo + name
	_row_boss.visible = true
	if _boss_por_senal:
		if not node.is_connected("health_changed", _on_boss_health):
			node.connect("health_changed", _on_boss_health)
		_update_boss(float(node.get("health")) / maxf(1.0, float(node.get("max_health"))) * 100.0)
	else:
		_update_boss(100.0)

func hide_boss() -> void:
	_boss_node = null
	_boss_por_senal = false
	_row_boss.visible = false

func _on_boss_health(health: float, max_health: float) -> void:
	_update_boss(health / maxf(1.0, max_health) * 100.0)

func _update_boss(por_ciento: float) -> void:
	_bar_boss.value = clampf(por_ciento, 0.0, 100.0)

## Result básico: mensaje central (la pantalla completa es fase 3).
func display_result(gano: bool) -> void:
	var palette: Palette = GameState.PALETTE
	_label_result.text = tr("RESULT_WIN") if gano else tr("GAME_OVER")
	_label_result.add_theme_color_override("font_color", palette.verde if gano else palette.rojo)
	_label_result.visible = true