extends CanvasLayer
## HUD — UI Kit v2 "SENTINEL.EXE" (T2, S5, mock page 2): compact header
## for the narrow canvas (180 px): three font-7 lines (32 px tall) —
## "TIME mm:ss · DEF: <stage> · Bajas NNNN", "Escaneo NN% · Infección NN%
## · XP N.N" and a bar row (heart icon + HEALTH + INFECTION kit segmented
## bars, 12 px segment / 3 px gap) — plus the boss/miniboss bar and the
## weapon/passive grids (2 columns, font-6 cells, 10 px icons, EMPTY
## slots). The original labels/bars keep their nodes and update logic,
## hidden inside the collapsed scene rows. All texts via tr() and inside
## the safe areas (notch). Damage numbers use the kit colors
## (damage_numbers).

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
## Narrow-canvas header (180 px): the stacked lines are compressed to three
## font-7 lines (32 px tall): two composed text lines + a bar row
## (_fila_bars: heart icon, HEALTH bar, INFECTION bar). The original labels
## keep their nodes and update logic, hidden inside the collapsed scene rows
## (FilaEstado1/FilaVida/FilaXP/FilaInfeccion).
var _header_vbox: VBoxContainer
var _label_header1: Label
var _label_header2: Label
var _fila_bars: HBoxContainer
var _notice: Label
var _row_weapons: HBoxContainer
var _row_passives: HBoxContainer
## Equipment grids (narrow canvas): the scene rows (WeaponsRow/PassivesRow,
## HBoxContainer — kept for the % lookups) each hold a single 2-column
## GridContainer; slots wrap in rows of 2 and the total width is fixed by
## the cells (2 × 88 px = 176 px = Margen/Column), not by the number of
## improvements. Without it, the horizontal HBox rows overflowed as the run
## added weapons/passives (icons pushed out of frame, header misaligned).
var _grid_weapons: GridContainer
var _grid_passives: GridContainer
var _row_boss: HBoxContainer
var _label_boss: Label
var _bar_boss: ProgressBar
var _player: Node2D
var _arsenal: Node
var _notice_t := 0.0
## Active boss/miniboss (top bar): node + whether it updates by signal.
var _boss_node: Node = null
var _boss_por_senal := false
## High infection notice (S5): sfx once when crossing the threshold (hysteresis
## of 60 so it does not repeat while kills rise).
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
	# Segmented bar colors per kit meaning (S1: one
	# color per meaning; set by the palette, not the scene).
	var palette: Palette = GameState.PALETTE
	(_bar_health as SegmentedBar).color_relleno = palette.verde
	(_bar_xp as SegmentedBar).color_relleno = palette.amarillo
	(_bar_infection as SegmentedBar).color_relleno = palette.magenta
	_label_def.text = tr("HUD_DEF")
	_compactar_header()
	_label_result.visible = false
	_notice.visible = false
	# HUD inside safe areas (notch/bar margins).
	UIManager.apply_safe_area($Margen)
	_player = get_tree().get_first_node_in_group("player")
	GameState.level_up.connect(_on_level_up)
	# The HUD only exists during the run (JUGANDO/PAUSA); hidden in
	# MENU/FIN so its bars are not drawn over the menus.
	GameState.state_changed.connect(_on_state_changed)
	_apply_visibilidad_por_estado()
	_preparar_grids_equipamiento()
	_conectar_arsenal()

## Compresses the header into three font-7 lines whose minimum widths fit
## the 176 px column (180 px canvas - 2 px margins each side):
##   line1 "TIME mm:ss · DEF: <stage> · Bajas NNNN" (~168 px),
##   line2 "Escaneo NN% · Infección NN% · XP N.N" (~148 px),
##   line3 heart icon + HEALTH bar + INFECTION bar (175 px).
## The scene rows (FilaEstado1, FilaVida, FilaXP, FilaInfeccion) are hidden
## but their labels and bars stay in the tree and keep being refreshed by
## _process (same update logic, same nodes); lines 1-2 are composed from
## the label texts and line 3 hosts the bars. The HEALTH/INFECTION bars
## stay visible during the run (check_project visibility contract for
## %HealthBar/%InfectionBar); the XP bar has no room beside both kit bars
## (87+87+72 px > 176 px), so it stays hidden inside FilaXP and keeps
## updating (its "XP N.N" text shows on line 2).
func _compactar_header() -> void:
	var columna := $Margen/Column as VBoxContainer
	var fila_estado := $Margen/Column/FilaEstado1 as Control
	if columna == null or fila_estado == null or _header_vbox != null:
		return
	fila_estado.visible = false
	_header_vbox = VBoxContainer.new()
	_header_vbox.add_theme_constant_override("separation", 0)
	columna.add_child(_header_vbox)
	columna.move_child(_header_vbox, 0)
	_label_header1 = _crear_linea_header()
	_label_header2 = _crear_linea_header()
	_header_vbox.add_child(_label_header1)
	_header_vbox.add_child(_label_header2)
	_compactar_fila_bars()
	_refrescar_lineas_header()

## Line 3: heart icon + HEALTH + INFECTION segmented bars in one HBox
## (12 + 87 + 72 px + 2 px separations = 175 px, inside the 176 px column).
## The bars and the icon are MOVED from their scene rows (FilaVida /
## FilaInfeccion), which stay in the tree hidden with the rest of the
## labels (update logic intact). Re-parenting (remove/add) loses the node
## owner and with it the %unique_name registration, so the owner (the scene
## root = this HUD) is restored after each move: %HealthBar/%InfectionBar
## keep resolving for the check_project contracts and keep their references.
func _compactar_fila_bars() -> void:
	var fila_vida := $Margen/Column/FilaVida as Control
	var fila_xp := $Margen/Column/FilaXP as Control
	var fila_infeccion := $Margen/Column/FilaInfeccion as Control
	_fila_bars = HBoxContainer.new()
	_fila_bars.add_theme_constant_override("separation", 2)
	_header_vbox.add_child(_fila_bars)
	if fila_vida != null:
		var icono_vida := fila_vida.get_node_or_null("IconoVida") as TextureRect
		if icono_vida != null:
			fila_vida.remove_child(icono_vida)
			_fila_bars.add_child(icono_vida)
			icono_vida.set_owner(self)
		if _bar_health != null and _bar_health.get_parent() == fila_vida:
			fila_vida.remove_child(_bar_health)
			_fila_bars.add_child(_bar_health)
			_bar_health.set_owner(self)
		fila_vida.visible = false
	if fila_xp != null:
		fila_xp.visible = false
	if fila_infeccion != null:
		if _bar_infection != null and _bar_infection.get_parent() == fila_infeccion:
			fila_infeccion.remove_child(_bar_infection)
			_fila_bars.add_child(_bar_infection)
			_bar_infection.set_owner(self)
		fila_infeccion.visible = false

func _crear_linea_header() -> Label:
	var lb := Label.new()
	lb.add_theme_font_size_override("font_size", 7)
	lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lb.custom_minimum_size = Vector2(0, 0)
	return lb

## Composes the stacked header lines from the refreshed label texts.
func _refrescar_lineas_header() -> void:
	if _label_header1 == null or _label_header2 == null:
		return
	_label_header1.text = "%s · %s · %s" % [str(_label_time.text), \
			str(_label_def.text), str(_label_kills.text)]
	_label_header2.text = "%s · %s · %s" % [str(_label_scan.text), \
			str(_label_infection.text), str(_label_xp.text)]

## Visibility per state: the HUD is only seen during the run. In MENU,
## stage selection and results it stays hidden (web start-screen bugfix:
## its bars overlapped the menu texts). With the level panel open
## (PAUSA) the HUD stays visible under the panel.
func _on_state_changed(_nuevo: int) -> void:
	_apply_visibilidad_por_estado()

func _apply_visibilidad_por_estado() -> void:
	visible = GameState.hud_debe_verse()

func _conectar_arsenal() -> void:
	_arsenal = get_tree().get_first_node_in_group("arsenal")
	if _arsenal != null:
		_arsenal.arsenal_cambiado.connect(_refresh_equipment)
		_refresh_equipment()

## Cell width of an equipment slot: two of these fit exactly the 176 px of
## Margen/Column on the 180 px canvas (2 px margin each side), so the
## equipment grids never overflow no matter how full the arsenal is.
const ANCHO_CELDA_EQUIPO := 88.0

## Puts a 2-column GridContainer inside each scene row (WeaponsRow/
## PassivesRow keep their HBoxContainer type and unique names; the grid is
## their single child). Slots then wrap in rows of 2 instead of piling up
## horizontally out of the canvas.
func _preparar_grids_equipamiento() -> void:
	_grid_weapons = _crear_grid_equipo(_row_weapons)
	_grid_passives = _crear_grid_equipo(_row_passives)

func _crear_grid_equipo(row: Container) -> GridContainer:
	if row == null:
		return null
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("separation", 0)
	row.add_child(grid)
	return grid

## Rebuilds the weapon and passive slots (only when the arsenal changes):
## icon + name + level (N.2, N.1...); if free slots remain a EMPTY slot
## is added (mock S5: "N.2  N.1  EMPTY"). Cells go into the 2-column grids.
func _refresh_equipment() -> void:
	if _arsenal == null or _grid_weapons == null or _grid_passives == null:
		return
	for h in _grid_weapons.get_children():
		h.queue_free()
	for h in _grid_passives.get_children():
		h.queue_free()
	for a in _arsenal.weapons:
		var a_dict: Dictionary = a
		_grid_weapons.add_child(_ranura(str(a_dict["data"].icono), \
				"%s N.%d" % [str(a_dict["data"].name), int(a_dict["level"])]))
	for p in _arsenal.passives:
		var p_dict: Dictionary = p
		_grid_passives.add_child(_ranura(str(p_dict["data"].icono), \
				"%s N.%d" % [tr(str(p_dict["data"].name_clave)), int(p_dict["level"])]))
	if _arsenal.weapons.size() < Arsenal.MAX_ARMAS:
		_grid_weapons.add_child(_ranura_vacia())
	if _arsenal.passives.size() < Arsenal.MAX_PASIVOS:
		_grid_passives.add_child(_ranura_vacia())

## Equipment slot (grid cell): icon + name and level on a single line.
## The cell has a bounded min width (88 px, two per row fit the 176 px of
## Margen/Column); the icon (10 px, size_flags 0) can never be collapsed by
## the cell, and the label (font 6, autowrap OFF, clipped, size_flags 3)
## shrinks to the cell's remaining width instead of stretching it out (the
## longest name "Antivirus_Drone N.2" is 69 px at font 6, inside the 77 px
## left by the icon + separation).
func _ranura(icon_path: String, text: String) -> Control:
	var caja := HBoxContainer.new()
	caja.add_theme_constant_override("separation", 1)
	caja.custom_minimum_size = Vector2(ANCHO_CELDA_EQUIPO, 0)
	var icono := TextureRect.new()
	icono.custom_minimum_size = Vector2(10, 10)
	icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icono.size_flags_horizontal = 0 # fixed: the cell never collapses the icon
	if icon_path != "" and ResourceLoader.exists(icon_path):
		icono.texture = load(icon_path)
	caja.add_child(icono)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 6)
	# Single line clipped to the cell: without clip_text a Label reports the
	# full text width as its minimum (80 px for the longest name at font 7),
	# which would push the cell (and the grid) past the 176 px of the canvas.
	label.clip_text = true
	label.size_flags_horizontal = 3 # fills and shrinks to the remaining width
	caja.add_child(label)
	return caja

## Free slot: EMPTY arsenal gap (dimmed name, no icon). Also a grid cell
## (same bounded width) so the EMPTY slots keep the columns aligned.
func _ranura_vacia() -> Control:
	var caja := HBoxContainer.new()
	caja.custom_minimum_size = Vector2(ANCHO_CELDA_EQUIPO, 0)
	var label := Label.new()
	label.text = tr("HUD_EMPTY")
	label.add_theme_font_size_override("font_size", 6)
	label.add_theme_color_override("font_color", GameState.PALETTE.linea)
	caja.add_child(label)
	return caja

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
		# Miniboss without health_changed signal: tracking by polling.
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
	# Run state (S5): TIME mm:ss, KILLS, SCAN %, DEF.
	_label_time.text = "%s %02d:%02d" % [tr("HUD_TIME"), \
			int(GameState.time / 60.0), int(GameState.time) % 60]
	_label_kills.text = "%s %04d" % [tr("HUD_KILLS"), GameState.kills]
	_label_scan.text = "%s %d%%" % [tr("HUD_SCAN"), int(round(GameState.progress_scan() * 100.0))]
	# Infection level (T8, S5): own segmented bar + kit magenta
	# color (besides the length, legible without relying on color alone).
	_bar_infection.set_proption(GameState.infection / 100.0)
	(_bar_infection as SegmentedBar).color_relleno = _color_infection(GameState.infection)
	_label_infection.text = "%s %d%%" % [tr("HUD_INFECTION"), int(GameState.infection)]
	_refrescar_lineas_header() # line2 includes infection/XP: composed after
	# every source label has been refreshed this frame
	if GameState.infection >= 70.0 and not _infection_alertada:
		_infection_alertada = true
		AudioManager.play_sfx("infection", 4)
	elif GameState.infection < 60.0:
		_infection_alertada = false

## Infection bar color per level (UI Kit v2, S1: INFECTION is
## magenta; one meaning per color, so the segment does not change color).
func _color_infection(_valor: float) -> Color:
	return GameState.PALETTE.magenta

## Scripted event notice (T8, S3): accessible subtitle reusing the
## HUD Notice label (the same one as "Level up!").
func display_event_notice(clave: String) -> void:
	_notice.text = tr("EVENTO_" + str(clave).to_upper())
	_notice.visible = true
	_notice_t = 3.0

## Boss/miniboss bar (T7, S8): `name` already comes translated; the elite
## label is prepended if the node is elite. The Corrupt Kernel boss updates
## via its health_changed signal; minibosses via polling in _process.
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

## Basic result: central message (the full screen is phase 3).
func display_result(gano: bool) -> void:
	var palette: Palette = GameState.PALETTE
	_label_result.text = tr("RESULT_WIN") if gano else tr("GAME_OVER")
	_label_result.add_theme_color_override("font_color", palette.verde if gano else palette.rojo)
	_label_result.visible = true