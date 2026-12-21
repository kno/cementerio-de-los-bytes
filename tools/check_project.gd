extends SceneTree
## Headless check of Phase 1 (skeleton T1 + gameplay T2).
## Uso: godot --headless --path . -s tools/check_project.gd
## 1) Comprobaciones estáticas (recursos, escenas, scripts, audio, texts).
## 2) Accelerated simulation of a full run: spawner, shots, kills,
##    bounded pool and scan to 100 %.
## 3) T12: death integrity (signal + kill + gem per damage source)
##    and deterministic fixed-step simulations (independent of pacing).
## Exits with code 1 if something is missing (RED) and 0 if all is there (GREEN).

## Simulation settings.
const TIME_SCALE_PRUEBA := 90.0 # el time de juego avanza 90x el real
const LIMITE_PARED_S := 600.0 # tope de time real de la simulación
## Fixed step of the deterministic simulation (T12/S2-S3): the engine runs
## frozen (Engine.time_scale = 0 + paused tree) and the harness drives each
## system by hand with this constant delta (tree order: physics then process).
## Thus the run development (level, arsenal, kills) does not depend on the
## real pacing (headless FPS) and is reproducible with the same seed.
const PASO_FIJO := 1.0 / 60.0
## Simulation steps per real frame (the level panel is attended between
## frames; the larger, the fewer frames and the less engine overhead).
const PASOS_POR_FRAME := 600
## Fixed seed of the simulated run: GameState seeds the world RNGs
## (group "world") from it, so the run development (and the panel upgrade
## order) is deterministic across runs. The real game still uses a random
## seed per run (main.gd: seed_run = -1).
## Value changed in T5 (12345 → 54321): with the diverse roll (S3), the
## deterministic "always accept the first option" sequence of 12345 never
## offers a passive in 7 level-ups (structural bias: at the start there are
## 2 weapon categories vs 1 passive). 54321 gives a varied sequence
## (weapon_level, weapon, weapon_level, passive, passive_level, ...) that
## exercises passive acquisition and upgrade.
const SEMILLA_FIJA := 54321

var fallos: Array[String] = []
var _gs: Node # GameState, accedido dinámicamente (con -s no hay identificador global).

func _initialize() -> void:
	# Wait one frame: autoloads receive _ready() when the tree starts.
	await process_frame
	_gs = root.get_node_or_null("GameState")
	_exige(_gs != null, "autoload GameState no accesible en la simulación")
	_check_ajustes()
	_check_autoloads()
	_check_buses()
	_check_paleta()
	_check_theme()
	await _check_uikit_v2()
	await _check_uikit_t2()
	_check_assets()
	_check_audio()
	_check_traducciones()
	_check_docs()
	_check_fase1_t2()
	_check_fase2()
	_check_descripciones()
	_check_roll_variedad()
	await _check_fase3_t6()
	await _check_fase3_t7()
	if _gs != null and ResourceLoader.exists("res://scenes/main.tscn"):
		await _check_panel_level()
		await _simular_run()
	await _check_fase3_t8()
	await _check_tactil_web()
	await _check_joystick_canvas()
	await _check_cementerio()
	await _check_cementerio2()
	await _check_integridad_death()
	await _check_hud_visibilidad()
	if fallos.is_empty():
		print("CHECK OK: Fases 1-3 completas (estático + run simulada + T6 + T7 + T8 + táctil web + joystick canvas T12 + cementerio T10 + playtest2 T11 + HUD por estado + integridad de death T12 + UI Kit v2 T1/T2)")
		quit(0)
	else:
		for f in fallos:
			printerr("FALLO: ", f)
		printerr("CHECK FALLIDO: %d problemas" % fallos.size())
		quit(1)

func _exige(cond: bool, msg: String) -> void:
	if not cond:
		fallos.append(msg)

func _check_ajustes() -> void:
	_exige(ProjectSettings.get_setting("rendering/renderer/rendering_method") == "gl_compatibility", "renderer no es gl_compatibility")
	# Portrait vertical orientation (user decision, orientation bugfix S2/S3).
	_exige(ProjectSettings.get_setting("display/window/size/viewport_width") == 180, "viewport_width != 180 (portrait)")
	_exige(ProjectSettings.get_setting("display/window/size/viewport_height") == 320, "viewport_height != 320 (portrait)")
	_exige(ProjectSettings.get_setting("display/window/handheld/orientation") == 1, "handheld/orientation != 1 (portrait)")
	var vw: int = int(ProjectSettings.get_setting("display/window/size/window_width_override", 0))
	var vh: int = int(ProjectSettings.get_setting("display/window/size/window_height_override", 0))
	_exige(vw % 180 == 0 and vh % 320 == 0, "el override de ventana (%dx%d) no es múltiplo entero del viewport 180x320" % [vw, vh])
	_exige(ProjectSettings.get_setting("display/window/stretch/mode") == "canvas_items", "stretch mode != canvas_items")
	_exige(ProjectSettings.get_setting("display/window/stretch/aspect") == "expand", "aspect != expand")
	_exige(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter") == 0, "filtro de texture no es nearest")
	for a in ["move_left", "move_right", "move_up", "move_down", "pause"]:
		_exige(InputMap.has_action(a), "falta acción de input " + a)

func _check_autoloads() -> void:
	for n in ["GameState", "SaveManager", "AudioManager", "UIManager", "Platform"]:
		_exige(ProjectSettings.has_setting("autoload/" + n), "falta autoload " + n)
		_exige(root.has_node(n), "autoload no instanciado: " + n)

func _check_buses() -> void:
	for b in ["Master", "Música", "SFX", "UI"]:
		_exige(AudioServer.get_bus_index(b) != -1, "falta bus " + b)

func _check_paleta() -> void:
	var p = load("res://resources/palette.tres")
	_exige(p != null, "falta resources/palette.tres")
	if p:
		_exige(p.colores().size() <= 16, "la paleta has más de 16 colores")
		# UI Kit v2 (SENTINEL.EXE, T1/S1): exact hex with fixed meaning.
		_exige(p.background == Color("070A12"), "paleta: background != #070A12")
		_exige(p.get("panel") == Color("0C1424"), "paleta: panel != #0C1424")
		_exige(p.get("linea") == Color("1E2B45"), "paleta: linea != #1E2B45")
		_exige(p.get("text") == Color("E6EEFF"), "paleta: text != #E6EEFF")
		_exige(p.cian == Color("3DE0FF"), "paleta: cian/sistema != #3DE0FF")
		_exige(p.verde == Color("7CFF5B"), "paleta: verde/health != #7CFF5B")
		_exige(p.amarillo == Color("FFC933"), "paleta: amarillo/alerta != #FFC933")
		_exige(p.magenta == Color("FF3EC8"), "paleta: magenta/infection != #FF3EC8")
		_exige(p.get("critico") == Color("FF4D5E"), "paleta: critico != #FF4D5E")
		_exige(p.rojo == Color("FF4D5E"), "paleta: rojo != #FF4D5E")

func _check_theme() -> void:
	var t = load("res://resources/theme/main_theme.tres") as Theme
	_exige(t != null, "falta resources/theme/main_theme.tres")
	if t:
		for e in ["normal", "hover", "pressed", "disabled", "focus"]:
			_exige(t.has_stylebox(e, "Button"), "theme: falta stylebox Button/" + e)
		_exige(t.has_stylebox("panel", "PanelContainer"), "theme: falta PanelContainer/panel")
		_exige(t.has_stylebox("background", "ProgressBar") and t.has_stylebox("fill", "ProgressBar"), "theme: falta ProgressBar")
		_exige(t.has_stylebox("panel", "TooltipPanel"), "theme: falta TooltipPanel")
		_exige(t.default_font != null, "theme: sin fuente por defecto")
		# UI Kit v2 (T1/S2): the two kit fonts present and applied.
		_exige(FileAccess.file_exists("res://assets/fonts/PressStart2P-Regular.ttf"), "falta assets/fonts/PressStart2P-Regular.ttf")
		_exige(FileAccess.file_exists("res://assets/fonts/IBMPlexMono-Regular.ttf"), "falta assets/fonts/IBMPlexMono-Regular.ttf")
		_exige(FileAccess.file_exists("res://assets/fonts/OFL-PressStart2P.txt"), "falta licencia OFL de Press Start 2P")
		_exige(FileAccess.file_exists("res://assets/fonts/OFL-IBMPlexMono.txt"), "falta licencia OFL de IBM Plex Mono")
		_exige(t.get_font("font", "Title") != null, "theme: sin fuente de titulares (variacion Title)")
		# Primary/secondary buttons (T1/S3) with touch size >= 44 px.
		for v in ["BotonPrimario", "BotonSecundario"]:
			_exige(t.has_stylebox("normal", v), "theme: falta stylebox normal en " + v)
		var b := Button.new()
		b.theme = t
		b.text = "JUGAR"
		root.add_child(b)
		var min_h := b.get_combined_minimum_size().y
		b.queue_free()
		_exige(min_h >= 44.0, "theme: botón con tamaño táctil %.0f px < 44" % min_h)

func _check_assets() -> void:
	var lista := [
		"player_idle_%d", "player_run_%d", "player_hurt_%d", "worm_walk_%d", "worm_death_%d",
	]
	for base in lista:
		for i in 4:
			var path: String = "res://assets/sprites/" + (base % i) + ".png"
			_exige(FileAccess.file_exists(path), "falta " + path)
	for r in ["sprites/ping_projectile.png", "sprites/byte_gem.png", "tilesets/placa_base.png",
			"ui/icon_health.png", "ui/icon_xp.png", "ui/icon_kills.png", "ui/icon_scan.png"]:
		_exige(FileAccess.file_exists("res://assets/" + r), "falta assets/" + r)
	for f in ["PressStart2P-Regular.ttf", "IBMPlexMono-Regular.ttf"]:
		_exige(FileAccess.file_exists("res://assets/fonts/" + f), "falta fuente " + f)

func _check_audio() -> void:
	for n in ["disparo_ping", "impacto", "death", "byte", "level_up", "dano"]:
		_exige(_hay_audio("sfx", n + "_1"), "falta sfx " + n + "_1")
		_exige(_hay_audio("sfx", n + "_2"), "falta sfx " + n + "_2")
	for n in ["hover", "click", "confirm", "error"]:
		_exige(_hay_audio("ui", n + "_1"), "falta ui " + n + "_1")
	for n in ["capa_1", "capa_2", "capa_3", "menu"]:
		_exige(_hay_audio("music", n), "falta música " + n)

func _hay_audio(dir: String, name: String) -> bool:
	for ext in ["ogg", "wav"]:
		if FileAccess.file_exists("res://assets/audio/%s/%s.%s" % [dir, name, ext]):
			return true
	return false

func _check_traducciones() -> void:
	_exige(ResourceLoader.exists("res://translations/translations.es.translation"), "falta traducción es compilada")
	_exige(ResourceLoader.exists("res://translations/translations.en.translation"), "falta traducción en compilada")
	_exige(TranslationServer.get_locale().begins_with("es"), "locale por defecto no es es")
	_exige(tr("MENU_PLAY") == "Jugar", "tr(MENU_PLAY) != Jugar en es")
	_exige(tr("RESULT_WIN") == "¡Escaneo completo!", "tr(RESULT_WIN) != mensaje de victoria en es")
	TranslationServer.set_locale("en")
	_exige(tr("MENU_PLAY") == "Play", "tr(MENU_PLAY) != Play en en")
	_exige(tr("RESULT_WIN") == "Scan complete", "tr(RESULT_WIN) != Scan complete en en")
	TranslationServer.set_locale("es")

func _check_docs() -> void:
	for d in ["ASSETS.md", "AUDIO.md", "CREDITS.md"]:
		_exige(FileAccess.file_exists("res://" + d), "falta " + d)

# --- UI Kit v2 (T1, S1-S3): palette/theme/fonts applied without loose hex -----

## Old palette hex that must not stay loose in scripts/ui or UI scenes
## (outside resources/palette.gd and the tools/ generators).
const HEX_VIEJOS: Array[String] = ["0B0F1A", "39FF14", "00E5FF", "FF2BD6", "FFD400", "FF3B30"]
const RUTAS_UI_AUDITADAS: Array[String] = [
	"res://scenes/hud.tscn", "res://scenes/level_up_panel.tscn",
]

func _check_uikit_v2() -> void:
	print("-- UI Kit v2 (T1): consumidores sin hex sueltos + números de daño --")
	var archivos: Array[String] = []
	for d in ["res://scripts/ui/", "res://scenes/ui/"]:
		var dir := DirAccess.open(d)
		if dir == null:
			fallos.append("no se pudo open " + d)
			continue
		dir.list_dir_begin()
		var n := dir.get_next()
		while n != "":
			if not dir.current_is_dir() and (n.ends_with(".gd") or n.ends_with(".tscn")):
				archivos.append(d + n)
			n = dir.get_next()
		dir.list_dir_end()
	archivos.append_array(RUTAS_UI_AUDITADAS)
	for r in archivos:
		var txt := FileAccess.get_file_as_string(r).to_upper()
		for h in HEX_VIEJOS:
			_exige(not txt.contains(h), "hex viejo #%s suelto en %s (use resources/palette.gd)" % [h, r])
	# Barra segmentada reutilizable (S3): segmento 12 px, hueco 3 px.
	var bs_path := "res://scripts/ui/segmented_bar.gd"
	_exige(ResourceLoader.exists(bs_path), "falta scripts/ui/segmented_bar.gd")
	if ResourceLoader.exists(bs_path):
		var bs = load(bs_path)
		var mapa_bs: Dictionary = bs.get_script_constant_map()
		_exige(float(mapa_bs.get("ANCHO_SEGMENTO", 0.0)) == 12.0, "segmented_bar: segmento != 12 px")
		_exige(float(mapa_bs.get("HUECO", 0.0)) == 3.0, "segmented_bar: hueco != 3 px")
	# Damage numbers (S1): critical=#FF4D5E, normal=#E6EEFF, heal=#7CFF5B.
	var p = GameState.PALETTE
	if p.get("critico") == null or p.get("text") == null:
		return # paleta aún sin las properties del kit; ya reportado
	var dn := CanvasLayer.new()
	dn.set_script(load("res://scripts/ui/damage_numbers.gd"))
	root.add_child(dn)
	var esperado := {"critico": p.critico, "normal": p.text, "curacion": p.verde}
	for type in esperado:
		dn.call("display", Vector2(10.0, 10.0), str(type), str(type))
	await process_frame
	var vistos := {}
	for l: Label in dn.get("_pool") + dn.get("_active").map(func(a): return a.n):
		var t := str(l.text)
		if esperado.has(t):
			vistos[t] = l.get_theme_color("font_color")
	dn.queue_free()
	for type in esperado:
		_exige(vistos.has(type), "damage_numbers: no se encontró la label de type '%s'" % type)
		if vistos.has(type):
			_exige(vistos[type] == esperado[type], \
					"damage_numbers: color de '%s' es %s, se esperaba %s" % [type, vistos[type], esperado[type]])

# --- UI Kit v2 (T2, S4-S6): title, HUD and level panel -------------------------

## New kit v2 keys (T2): they exist and resolve in es and en (no key
## cruda como text).
const CLAVES_UIKIT_T2: Array[String] = [
	"TITLE_HEADER", "TITLE_COPYRIGHT", "TITLE_CONSOLA_MEM", "TITLE_CONSOLA_MONTAR",
	"TITLE_CONSOLA_PROCESOS", "TITLE_CONSOLA_INFECTION", "MENU_SALIR_WEB",
	"MENU_RECORD", "RECORD_KILLS", "MENU_NMAX", "HUD_TIME", "HUD_DEF",
	"HUD_EMPTY", "PANEL_LEVEL_TITULO", "PANEL_BUILD", "PANEL_PIE", "BTN_SKIP_XP",
	"CARD_NUEVO",
]

func _check_uikit_t2() -> void:
	print("-- UI Kit v2 (T2): S4 título · S5 HUD · S6 panel de level --")
	_check_t2_traducciones()
	await _check_t2_titulo()
	await _check_t2_hud()
	await _check_t2_panel()

func _check_t2_traducciones() -> void:
	for loc in ["es", "en"]:
		TranslationServer.set_locale(loc)
		for k in CLAVES_UIKIT_T2:
			_exige(tr(k) != k and tr(k) != "", "falta traducción %s de %s" % [loc, k])
	TranslationServer.set_locale("es")

## S4: headers, console window with writing effect, touch buttons
## (JUGAR primary), QUIT with visible reason on web and RECORD/KILLS/N.MAX line.
func _check_t2_titulo() -> void:
	var path := "res://scenes/ui/menu.tscn"
	if not ResourceLoader.exists(path):
		fallos.append("S4: falta " + path)
		return
	_gs.call("set_state", 0)
	var menu: CanvasLayer = load(path).instantiate()
	root.add_child(menu)
	await process_frame
	# Mock: the header shows the text WITHOUT its version suffix (the version
	# lives only at the right, %VerLabel): both sides apply the same strip as
	# menu.gd _ready (replace " · V1.0", then trim a trailing "·").
	var cabecera_esperada := str(tr("TITLE_HEADER")).replace(" · V1.0", "")
	if cabecera_esperada.ends_with("·"):
		cabecera_esperada = cabecera_esperada.strip_edges()
	var cabecera: Label = menu.get_node_or_null("%Header")
	_exige(cabecera != null and str(cabecera.text) == cabecera_esperada, \
			"S4: el título no muestra la cabecera '%s' (%s)" % [cabecera_esperada, \
					str(cabecera.text) if cabecera != null else "sin node %Header"])
	var copyright_lbl: Label = menu.get_node_or_null("%Copyright")
	_exige(copyright_lbl != null and str(copyright_lbl.text) == tr("TITLE_COPYRIGHT"), \
			"S4: falta la línea '(C) 1994 BYTEWORKS · ANTIVIRUS'")
	# Console window with writing effect: at instantiation the rows show a
	# PARTIAL text; completar_consola() finishes the 4 rows already.
	var txt1: Label = menu.get_node_or_null("%ConTxt1")
	_exige(txt1 != null, "S4: falta la ventana de consola (%ConTxt1)")
	if txt1 != null:
		var parcial := str(txt1.text)
		menu.call("completar_consola")
		var txt4: Label = menu.get_node_or_null("%ConTxt4")
		_exige(txt1.text.length() > parcial.length() and txt4 != null \
				and str(txt4.text) != "", \
				"S4: completar_consola() no muestra las 4 líneas MEM CHK/MONTAR/PROCESOS/INFECTIÓN")
	# Buttons: JUGAR primary and the three with touch >= 44 px.
	var jugar: Button = menu.get_node_or_null("%PlayButton")
	var options: Button = menu.get_node_or_null("%OptionsButton")
	var salir: Button = menu.get_node_or_null("%QuitButton")
	_exige(jugar != null and jugar.theme_type_variation == &"BotonPrimario", \
			"S4: JUGAR no usa la variación BotonPrimario del theme")
	for b in [jugar, options, salir]:
		if b == null:
			continue
		_exige(b.get_combined_minimum_size().y >= 44.0, \
				"S4: botón '%s' con táctil %.0f px < 44" % [b.name, b.get_combined_minimum_size().y])
	# QUIT on web: disabled with the SHORT text and the reason in its own
	# visible line (%QuitReason, autowrapped); off web, active. Mirrors the
	# web branch of menu.gd _ready (the long concatenated web text was
	# removed: it clipped on narrow canvases).
	var motivo: Label = menu.get_node_or_null("%QuitReason")
	if OS.has_feature("web"):
		_exige(salir != null and salir.disabled \
				and str(salir.text) == tr("MENU_QUIT").to_upper() \
				and motivo != null and motivo.visible \
				and str(motivo.text) == tr("MENU_SALIR_WEB"), \
				"S4: en web SALIR debe estar deshabilitado con texto corto y %QuitReason visible con el motivo")
	else:
		_exige(salir != null and not salir.disabled, "S4: SALIR no debería estar deshabilitado fuera de web")
	# Footer RÉCORD / KILLS / N.MÁX in 3 columns (SaveManager data).
	var record_txt := _t2_text_arbol(menu.get_node_or_null("Margen/Column/Footer"))
	_exige(record_txt.contains(tr("MENU_RECORD")) and record_txt.contains(tr("RECORD_KILLS")) \
			and record_txt.contains(tr("MENU_NMAX")), \
			"S4: falta la línea RÉCORD/KILLS/N.MÁX (%s)" % record_txt)
	menu.queue_free()
	await process_frame

## The 4 title console lines, joined (same order as menu.gd).
func _t2_consola_completa() -> String:
	var lineas: Array[String] = [tr("TITLE_CONSOLA_MEM"), tr("TITLE_CONSOLA_MONTAR"), \
			tr("TITLE_CONSOLA_PROCESOS"), tr("TITLE_CONSOLA_INFECTION")]
	# The console paints the 4 messages in 2 paired lines (compact menu
	# T14/T16); the check verifies the 4 messages, not their line layout.
	return "\n".join([lineas[0] + " · " + lineas[1], lineas[2] + " · " + lineas[3]])

## S5: rows TIME/KILLS/SCAN/DEF, HEALTH x/y and XP N.x and INFECTION % with
## kit segmented bars, and weapon/passive slots with level and name.
func _check_t2_hud() -> void:
	_gs.call("new_run", SEMILLA_FIJA)
	_gs.set("level", 4)
	_gs.set("xp", 2)
	_gs.set("time", 272.0) # 04:32
	_gs.set("run_duration", 650.0) # 272/650 = 42 % de scan (mock S5)
	_gs.set("kills", 128)
	_gs.set("infection", 42.0)
	var hud: CanvasLayer = load("res://scenes/hud.tscn").instantiate()
	root.add_child(hud)
	await process_frame
	await process_frame
	var lbl_time: Label = hud.get_node_or_null("%TimeLabel")
	_exige(lbl_time != null and str(lbl_time.text).begins_with(tr("HUD_TIME")) \
			and str(lbl_time.text).contains("04:32"), \
			"S5: TIME no muestra mm:ss (%s)" % (str(lbl_time.text) if lbl_time != null else "sin node"))
	var lbl_kills: Label = hud.get_node_or_null("%KillsLabel")
	_exige(lbl_kills != null and str(lbl_kills.text).contains("0128"), \
			"S5: KILLS no muestra 0128 (%s)" % (str(lbl_kills.text) if lbl_kills != null else "sin node"))
	var lbl_scan: Label = hud.get_node_or_null("%ScanLabel")
	_exige(lbl_scan != null and str(lbl_scan.text).contains("42%"), \
			"S5: SCAN no muestra el %% (%s)" % (str(lbl_scan.text) if lbl_scan != null else "sin node"))
	var lbl_def: Label = hud.get_node_or_null("%DefLabel")
	_exige(lbl_def != null and str(lbl_def.text) == tr("HUD_DEF"), \
			"S5: falta 'DEF: /SECTOR-7' (%s)" % (str(lbl_def.text) if lbl_def != null else "sin node"))
	# Kit segmented bars (12 px segment / 3 px gap).
	var bars: Dictionary = {}
	for name in ["%HealthBar", "%XPBar", "%InfectionBar"]:
		var b: Control = hud.get_node_or_null(name)
		_exige(b is SegmentedBar, "S5: %s no es una bar segmentada del kit" % name)
		bars[name] = b
	var b_inf: Control = bars.get("%InfectionBar")
	if b_inf != null:
		_exige(int(b_inf.get("segmentos_llenos")) == 2, \
				"S5: INFECTIÓN 42%% no refleja la bar segmentada (%d segmentos de 5)" \
				% int(b_inf.get("segmentos_llenos")))
	var lbl_xp: Label = hud.get_node_or_null("%XPLabel")
	_exige(lbl_xp != null and str(lbl_xp.text).contains(tr("HUD_XP")) and str(lbl_xp.text).contains("N.4"), \
			"S5: XP no muestra 'XP N.4' (%s)" % (str(lbl_xp.text) if lbl_xp != null else "sin node"))
	# The HUD is only seen with a run in course (the arsenal auto-equips with
	# the player), so the slots are checked on a real run further
	# down; here only the rows exist.
	var weapons_row: HBoxContainer = hud.get_node_or_null("%WeaponsRow")
	_exige(weapons_row != null and hud.get_node_or_null("%PassivesRow") != null, \
			"S5: el HUD no has las rows de weapons/passives")
	hud.queue_free()
	await process_frame
	# With real run: the weapon slot carries name and level (Ping.exe N.1).
	_gs.call("set_state", 0)
	_gs.set("stage_solicitada", -1)
	var main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_menu", true)
	root.add_child(main)
	await process_frame
	await process_frame
	var hud2: CanvasLayer = main.get_node_or_null("HUD")
	var row2: HBoxContainer = hud2.get_node_or_null("%WeaponsRow") if hud2 != null else null
	var txt := _t2_text_arbol(row2) if row2 != null else ""
	_exige(txt.contains("N.1") and txt.contains("Ping"), \
			"S5: la ranura de weapon no muestra name + level (Ping ... N.1): '%s'" % txt)
	var passives_row: HBoxContainer = hud2.get_node_or_null("%PassivesRow") if hud2 != null else null
	_exige(passives_row != null and _t2_text_arbol(passives_row).contains(tr("HUD_EMPTY")), \
			"S5: la row de passives sin passives no muestra la ranura VACÍA")
	main.queue_free()
	_gs.set("stage_solicitada", -1)
	_gs.call("set_state", 0)
	await process_frame

## Text of all Labels of the subtree (slot checks).
func _t2_text_arbol(n: Node) -> String:
	var out := ""
	if n is Label:
		out += (n as Label).text + " "
	for h in n.get_children():
		out += _t2_text_arbol(h)
	return out

## S6: cabecera 'SUBIDA DE LEVEL · N.x → N.y', ELIGE UNA MEJORA, TU BUILD,
## cards with arrow (N.2 → N.3 / NEW), footer TOUCH AN UPGRADE, buttons
## REINTENTAR (n) táctiles y OMITIR · +50 XP otorgando +50 XP reales.
func _check_t2_panel() -> void:
	_gs.call("set_state", 0)
	_gs.set("stage_solicitada", -1)
	var main = load("res://scenes/main.tscn").instantiate()
	main.set("run_seed", SEMILLA_FIJA)
	main.set("skip_menu", true)
	root.add_child(main)
	await process_frame
	await process_frame
	var panel: Node = main.get_node_or_null("PanelNivel")
	if panel == null:
		fallos.append("S6: main.tscn sin node PanelNivel")
		main.queue_free()
		_gs.call("set_state", 0)
		await process_frame
		return
	# High level: +50 XP on skip does NOT cause another level-up (the test measures
	# the exact +50, not the chaining of level-ups).
	_gs.set("level", 20)
	_gs.set("xp", 0)
	_gs.call("gain_xp", int(_gs.call("xp_necesaria"))) # 20 -> 21, abre el panel
	await process_frame
	_exige(bool(panel.call("is_open")), "S6: el panel no se abrió al raise de level")
	var title: String = str(panel.get("_titulo").text if panel.get("_titulo") != null else "")
	_exige(title == tr("PANEL_LEVEL_TITULO") % [20, 21], \
			"S6: cabecera '%s' != '%s'" % [title, tr("PANEL_LEVEL_TITULO") % [20, 21]])
	var subtitle: String = str(panel.get("_subtitle").text if panel.get("_subtitle") != null else "")
	_exige(subtitle == tr("PANEL_SUBTITLE"), "S6: falta 'ELIGE UNA MEJORA' (%s)" % subtitle)
	var build: String = str(panel.get("_build").text if panel.get("_build") != null else "")
	_exige(build.contains(tr("PANEL_BUILD")) and build.contains("N.1"), \
			"S6: la línea TU BUILD no muestra el arsenal actual ('%s')" % build)
	var footer: String = str(panel.get("_footer").text if panel.get("_footer") != null else "")
	_exige(footer.contains(tr("PANEL_PIE")), "S6: falta el footer 'TOCA UNA MEJORA PARA INSTALARLA' (%s)" % footer)
	var br: Button = panel.get("_button_retry")
	var bo: Button = panel.get("_button_skip")
	_exige(br != null and str(br.text).contains("("), \
			"S6: REINTENTAR no muestra el nº de reintentos ('%s')" % (str(br.text) if br != null else "sin botón"))
	_exige(bo != null and str(bo.text).contains("+50"), \
			"S6: OMITIR no anuncia el +50 XP ('%s')" % (str(bo.text) if bo != null else "sin botón"))
	for b in [br, bo]:
		if b != null:
			_exige(b.get_combined_minimum_size().y >= 44.0, \
					"S6: botón '%s' con táctil %.0f px < 44" % [b.name, b.get_combined_minimum_size().y])
	# Cards: each carries a level arrow (N.x → N.y) or NEW.
	var container: Node = panel.get("_container")
	var cards := 0
	if container != null:
		for card in container.get_children():
			cards += 1
			var txt := _t2_text_arbol(card)
			_exige(txt.contains("→") or txt.contains(tr("CARD_NUEVO")), \
					"S6: la card no muestra arrow (N.x → N.y) ni NUEVO: '%s'" % txt)
	_exige(cards == 3, "S6: el panel no ofrece 3 cards (%d)" % cards)
	# OMITIR otorga +50 XP reales (level 21 necesita 65: no hay otra subida).
	_gs.set("xp", 0)
	var level_antes := int(_gs.get("level"))
	panel.call("_skip")
	await process_frame
	_exige(int(_gs.get("level")) == level_antes, "S6: OMITIR subió de level (debería dar solo +50 XP)")
	_exige(int(_gs.get("xp")) == 50, "S6: OMITIR no otorgó +50 XP (xp = %d)" % int(_gs.get("xp")))
	_exige(not bool(panel.call("is_open")), "S6: el panel no se cerró al skip")
	main.queue_free()
	_gs.set("stage_solicitada", -1)
	_gs.call("set_state", 0)
	await process_frame

# --- Fase 1, T2: estáticos ----------------------------------------------------

func _check_fase1_t2() -> void:
	# The main scene must be the run (main.tscn), not the boot.
	_exige(ResourceLoader.exists("res://scenes/main.tscn"), "falta scenes/main.tscn")
	_exige(str(ProjectSettings.get_setting("application/run/main_scene")) == "res://scenes/main.tscn",
			"run/main_scene no es res://scenes/main.tscn")
	# Escenas modulares.
	for r in ["scenes/player.tscn", "scenes/worm.tscn", "scenes/hud.tscn", "scenes/ping_projectile.tscn"]:
		_exige(ResourceLoader.exists("res://" + r), "falta " + r)
	# Scripts of the T2 systems.
	for r in [
		"scripts/main.gd",
		"scripts/player/player.gd",
		"scripts/enemies/worm.gd",
		"scripts/weapons/weapon_data.gd",
		"scripts/weapons/ping_projectile.gd",
		"scripts/systems/spatial_grid.gd",
		"scripts/systems/node_pool.gd",
		"scripts/systems/spawner.gd",
		"scripts/systems/touch_joystick.gd",
		"scripts/systems/bytes.gd",
		"scripts/ui/hud.gd",
		"scripts/ui/damage_numbers.gd",
	]:
		_exige(FileAccess.file_exists("res://" + r), "falta " + r)
	# Data of the Ping.exe weapon (WeaponData .tres).
	var wd = load("res://resources/weapons/ping_exe.tres")
	_exige(wd != null, "falta resources/weapons/ping_exe.tres")
	if wd != null:
		for campo in ["dano", "cadencia", "projectiles", "penetracion", "speed", "prob_critico", "mult_critico", "rango"]:
			_exige(wd.get(campo) != null, "WeaponData sin campo " + campo)

# --- Fase 2: estáticos ---------------------------------------------------------

const ARMAS_FASE2: Array[String] = [
	"ping_exe", "firewall_dll", "pulso_emp", "scan_beam", "antivirus_drone", "sudo_strike",
	"ping_of_death", "great_firewall", "blackout", "deep_scan",
]
const PASIVOS_FASE2: Array[String] = ["ram_extra", "cpu_overclock", "ssd", "fan", "cable_usb", "fuente_poder"]

func _check_fase2() -> void:
	# Weapons (base + evolutions) as .tres with WeaponData and data levels.
	for r in ARMAS_FASE2:
		var path := "res://resources/weapons/%s.tres" % r
		var wd = null
		if ResourceLoader.exists(path):
			wd = load(path)
		_exige(wd != null, "falta " + path)
		if wd != null:
			var levels = wd.get("levels")
			_exige(levels != null and levels.size() >= 1, path + " sin levels de WeaponStats")
			_exige(wd.get("modo") != null, path + " sin modo de disparo")
	# Passives as .tres with PassiveData.
	for r in PASIVOS_FASE2:
		var path := "res://resources/passives/%s.tres" % r
		var pd = null
		if ResourceLoader.exists(path):
			pd = load(path)
		_exige(pd != null, "falta " + path)
		if pd != null:
			_exige(pd.get("id") != null and str(pd.get("id")) != "", path + " sin id")
			_exige(int(pd.get("max_level")) >= 2, path + " sin max_level")
	# Scripts and scenes of the Phase 2 gameplay.
	for r in [
		"scripts/weapons/arsenal.gd", "scripts/weapons/weapon_stats.gd",
		"scripts/weapons/wave_effect.gd", "scripts/fx/spark.gd",
		"scripts/passives/passive_data.gd", "scripts/systems/roll.gd",
		"scripts/ui/level_up_panel.gd", "scenes/level_up_panel.tscn",
		"scenes/wave_effect.tscn", "scenes/spark.tscn",
	]:
		_exige(FileAccess.file_exists("res://" + r), "falta " + r)
	# GameState stores seed and quarantine (deterministic roll per run).
	if _gs != null:
		_exige(_gs.get("seed") != null, "GameState sin seed")
		_exige(_gs.get("quarantine") != null, "GameState sin quarantine")
	# Roll determinista: misma seed -> mismas options; quarantine respetada.
	_check_roll()
	# Firing sfx per new weapon.
	for n in ["disparo_firewall", "disparo_emp", "disparo_scan", "disparo_drone", "disparo_sudo"]:
		_exige(_hay_audio("sfx", n + "_1"), "falta sfx " + n + "_1")
	# Provisional sprites: new weapon/passive icons and projectiles.
	for r in _paths_sprites_fase2():
		_exige(FileAccess.file_exists("res://assets/" + r), "falta assets/" + r)
	# New es/en texts.
	_exige(tr("PANEL_TITLE") == "Actualización disponible", "tr(PANEL_TITLE) != mensaje es")
	_exige(tr("BTN_RETRY") == "Reintentar", "tr(BTN_RETRY) != es")
	_exige(tr("BTN_QUARANTINE") == "Poner en quarantine", "tr(BTN_QUARANTINE) != es")
	_exige(tr("BTN_SKIP") == "Omitir", "tr(BTN_SKIP) != es")
	TranslationServer.set_locale("en")
	_exige(tr("PANEL_TITLE") == "Update available", "tr(PANEL_TITLE) != mensaje en")
	TranslationServer.set_locale("es")

func _paths_sprites_fase2() -> Array[String]:
	var r: Array[String] = []
	for a in ["ping", "firewall", "emp", "scan", "drone", "sudo", "ping_of_death", "great_firewall", "blackout", "deep_scan"]:
		r.append("ui/icon_weapon_%s.png" % a)
	for p in ["ram", "cpu", "ssd", "fan", "usb", "power"]:
		r.append("ui/icon_passive_%s.png" % p)
	r.append("sprites/projectile_sudo.png")
	r.append("sprites/projectile_drone.png")
	r.append("sprites/wave_ring.png")
	return r

func _fixture_roll(quarantine: Array[String] = []) -> Dictionary:
	var weapons: Array = []
	var all_weapons: Array = []
	for r in ARMAS_FASE2:
		var path := "res://resources/weapons/%s.tres" % r
		all_weapons.append(path)
	weapons.append({"path": "res://resources/weapons/ping_exe.tres", "level": 2, "max_level": 5})
	var passives: Array = []
	var all_passives: Array = []
	for r in PASIVOS_FASE2:
		var path := "res://resources/passives/%s.tres" % r
		all_passives.append(path)
	passives.append({"path": "res://resources/passives/ram_extra.tres", "level": 1, "max_level": 5})
	return {
		"seed": 12345, "reintentos": 0,
		"weapons": weapons, "passives": passives,
		"quarantine": quarantine,
		"evolucion": "",
		"max_weapons": 6, "max_passives": 6,
		"all_weapons": all_weapons, "all_passives": all_passives,
	}

func _check_roll() -> void:
	var path_script := "res://scripts/systems/roll.gd"
	if not ResourceLoader.exists(path_script):
		return # ya reportado como falta
	var s = load(path_script)
	var f := _fixture_roll()
	var a: Array = s.call("generate", f)
	var b: Array = s.call("generate", _fixture_roll())
	_exige(a.size() == 3, "el roll no devuelve 3 options (%d)" % a.size())
	_exige(JSON.stringify(a) == JSON.stringify(b), "el roll no es determinista con la misma seed")
	# Sin duplicados.
	var vistos := {}
	var duplicado := false
	for o in a:
		var id: String = o.get("id")
		if vistos.has(id):
			duplicado = true
		vistos[id] = true
	_exige(not duplicado, "el roll devolvió options duplicadas")
	# Quarantine: the excluded option does not come back.
	if not a.is_empty():
		var id_excluida: String = a[0].get("id")
		var excluida: Array[String] = [id_excluida]
		for c in range(5):
			var f2 := _fixture_roll(excluida)
			f2["reintentos"] = c
			var r: Array = s.call("generate", f2)
			for o in r:
				_exige(str(o.get("id")) != id_excluida,
						"la opción en quarantine (%s) siguió saliendo en el roll" % id_excluida)

# --- T5 (S1/S4): descriptions in the Resources ---------------------------------

## Each WeaponData/PassiveData carries a description key and generates non-
## empty text in es and en, with real numbers of the resource and no unresolved keys.
func _check_descripciones() -> void:
	print("-- T5: descripciones de weapons y passives (S1/S4) --")
	for r in ARMAS_FASE2:
		var path := "res://resources/weapons/%s.tres" % r
		var wd = null
		if ResourceLoader.exists(path):
			wd = load(path)
		if wd == null:
			continue # ya reportado como falta
		_exige(wd.has_method("description"), path + ": WeaponData sin description()")
		_exige(str(wd.get("description_clave")) != "", path + ": WeaponData sin description_clave")
		if not wd.has_method("description"):
			continue
		TranslationServer.set_locale("es")
		var d_es: String = str(wd.call("description"))
		var d_es_m: String = str(wd.call("description", 1, 2))
		TranslationServer.set_locale("en")
		var d_en: String = str(wd.call("description"))
		_exige(d_es != "", path + ": descripción es vacía")
		_exige(d_en != "", path + ": descripción en vacía")
		_exige(d_es_m != "", path + ": descripción de mejora es vacía")
		_exige(_has_numero(d_es), path + ": descripción es sin números")
		_exige(not _clave_filtrada(d_es, ["DESC_", "STAT_"]), \
				path + ": clave de traducción sin resolver en es (%s)" % d_es)
		_exige(not _clave_filtrada(d_en, ["DESC_", "STAT_"]), \
				path + ": clave de traducción sin resolver en en (%s)" % d_en)
	for r in PASIVOS_FASE2:
		var path := "res://resources/passives/%s.tres" % r
		var pd = null
		if ResourceLoader.exists(path):
			pd = load(path)
		if pd == null:
			continue
		_exige(pd.has_method("description"), path + ": PassiveData sin description()")
		_exige(str(pd.get("description_clave")) != "", path + ": PassiveData sin description_clave")
		if not pd.has_method("description"):
			continue
		TranslationServer.set_locale("es")
		var d_es: String = str(pd.call("description"))
		var d_es_m: String = str(pd.call("description", 1, 2))
		TranslationServer.set_locale("en")
		var d_en: String = str(pd.call("description"))
		_exige(d_es != "", path + ": descripción es vacía")
		_exige(d_en != "", path + ": descripción en vacía")
		_exige(d_es_m != "", path + ": descripción de mejora es vacía")
		_exige(_has_numero(d_es), path + ": descripción es sin números")
		_exige(not _clave_filtrada(d_es, ["DESC_", "EF_"]), \
				path + ": clave de traducción sin resolver en es (%s)" % d_es)
		_exige(not _clave_filtrada(d_en, ["DESC_", "EF_"]), \
				path + ": clave de traducción sin resolver en en (%s)" % d_en)
	TranslationServer.set_locale("es")

func _has_numero(s: String) -> bool:
	for c in s:
		if c >= "0" and c <= "9":
			return true
	return false

func _clave_filtrada(s: String, prefijos: Array) -> bool:
	for p in prefijos:
		if s.contains(str(p)):
			return true
	return false

# --- T5 (S3): category variety in the roll --------------------------------------

## With a mixed arsenal (>=3 categories available) the 3 options come from
## categorías distintas (varias seeds). Con arsenal casi completo solo
## distinct categories when there is variety; if not, only upgrade
## categories remain and the quarantine is respected.
func _check_roll_variedad() -> void:
	print("-- T5: variedad de categorías en el roll (S3) --")
	var path_script := "res://scripts/systems/roll.gd"
	if not ResourceLoader.exists(path_script):
		return # ya reportado como falta
	var s = load(path_script)
	# (b1) Arsenal mixto: 1 weapon equipada subible + 5 weapons nuevas, 1 passive
	# equipado subible + 5 passives nuevos → 4 categorías disponibles.
	for seed in [1, 7, 42, 999, 12345, 65535]:
		var f := _fixture_roll()
		f["seed"] = seed
		var r: Array = s.call("generate", f)
		_exige(r.size() == 3, "roll mixto seed %d: no devolvió 3 options (%d)" % [seed, r.size()])
		var types := {}
		for o in r:
			types[str(o.get("type", ""))] = true
		_exige(types.size() == 3, "roll mixto seed %d: %d categorías distintas (esperaba 3): %s" \
				% [seed, types.size(), JSON.stringify(r)])
	# (b2) Nearly complete arsenal: 6 weapons equipped (5 upgradable, 1 at max)
	# and 6 passives at max → no new slots; only weapon_level category.
	var f2 := _fixture_roll()
	f2["weapons"] = []
	for i in range(6):
		var path := "res://resources/weapons/%s.tres" % ARMAS_FASE2[i]
		f2["weapons"].append({"path": path, "level": 1 if i < 5 else 5, "max_level": 5})
	f2["passives"] = []
	for r in PASIVOS_FASE2:
		f2["passives"].append({"path": "res://resources/passives/%s.tres" % r, "level": 5, "max_level": 5})
	var excluidas: Array[String] = [
			"weapon_level:" + str(f2["weapons"][0]["path"]),
			"weapon_level:" + str(f2["weapons"][1]["path"]),
		]
	f2["quarantine"] = excluidas
	for seed in [3, 77, 2024]:
		f2["seed"] = seed
		var r2: Array = s.call("generate", f2)
		_exige(r2.size() == 3, "casi completo seed %d: %d options" % [seed, r2.size()])
		for o in r2:
			_exige(not excluidas.has(str(o.get("id"))), \
					"casi completo: la opción en quarantine (%s) salió" % str(o.get("id")))
			_exige(str(o.get("type")) == "weapon_level", \
					"casi completo: type inesperado (%s) con arsenal completo" % str(o.get("type")))

# --- Bugfix orientación/panel (T4, S1-S5): encaje y encadenado ----------------

## (a) The panel rectangle with 3 options must fit inside the vertical
## viewport and be centered horizontally. (b) Chained level-ups
## (>=5 in a row) always accepting the first option: final level >= 6, the
## game resumes after each close and GameState.panel_level returns to false.
func _check_panel_level() -> void:
	print("-- Panel de level: encaje en viewport 180x320 + encadenado --")
	# Headless starts with a square window; the project window override
	# (540x960, integer multiple x3) is forced so the visible rect
	# matches the base viewport 180x320 as in the real execution.
	root.size = Vector2i(540, 960)
	await process_frame
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	# Isolation (T8): the panel is a UI/flow test; a new run
	# guarantees clean level/XP/infection (without residues of previous
	# checks, e.g. residual infection that would cut the exact XP of the
	# first gain_xp) and fixed seed for the roll.
	_gs.call("new_run", SEMILLA_FIJA)
	# Frozen world (time_scale 0): the test is UI/flow, not
	# gameplay; so no stray kill gives XP and alters the chaining.
	Engine.time_scale = 0.0
	var panel: Node = main.get_node_or_null("PanelNivel")
	_exige(panel != null, "main.tscn sin node PanelNivel")
	if panel == null:
		main.queue_free()
		return
	var vp: Vector2 = root.get_visible_rect().size
	_exige(vp == Vector2(180, 320), "visible rect != 180x320 (es %s)" % vp)
	# (a) Open the panel with 3 options and measure its rectangle.
	_gs.call("gain_xp", int(_gs.call("xp_necesaria")))
	await process_frame
	_exige(bool(panel.call("is_open")), "el panel no se abrió al raise de level")
	var options: Array = panel.get("_options")
	_exige(options.size() == 3, "el panel no ofrece 3 options (%d)" % options.size())
	if not panel.has_method("rectangulo_panel"):
		fallos.append("el panel no expone rectangulo_panel() para la comprobación de encaje")
	else:
		var rect: Rect2 = panel.call("rectangulo_panel")
		_exige(rect.position.x >= -0.5 and rect.position.y >= -0.5 \
				and rect.end.x <= vp.x + 0.5 and rect.end.y <= vp.y + 0.5, \
				"el panel desborda el viewport %s: rect %s" % [vp, rect])
		_exige(absf(rect.get_center().x - vp.x * 0.5) <= 1.0, \
				"el panel no está centrado horizontalmente (centro %.1f, viewport %.1f)" % [rect.get_center().x, vp.x * 0.5])
	# (c) T5/S2: regenerating cards (Retry) leaves the container with only
	# the current options: the old ones are removed NOW (no orphans).
	panel.call("_retry")
	var container: Node = panel.get("_container")
	_exige(container != null, "el panel no expone _container")
	if container != null:
		var options_n: Array = panel.get("_options")
		var visibles := 0
		for h in container.get_children():
			if h.visible:
				visibles += 1
		_exige(container.get_child_count() == options_n.size(), \
				"quedaron cards huérfanas tras Reintentar (%d hijos, %d options)" \
				% [container.get_child_count(), options_n.size()])
		_exige(visibles == options_n.size(), \
				"tras Reintentar hay %d cards visibles y %d options" % [visibles, options_n.size()])
	# (b) Chaining: 5 level-ups in a row accepting the first option.
	for i in 5:
		if not bool(panel.call("is_open")):
			_gs.call("gain_xp", int(_gs.call("xp_necesaria")))
			await process_frame
		_exige(bool(panel.call("is_open")), "el panel no se abrió en la subida encadenada %d" % (i + 1))
		panel.call("aceptar_primera_para_prueba")
		await process_frame
		_exige(bool(_gs.call("jugando")), "el juego no se reanudó tras aceptar (iteración %d)" % (i + 1))
		_exige(not bool(_gs.get("panel_level")), "GameState.panel_level quedó en true tras aceptar (iteración %d)" % (i + 1))
	_exige(int(_gs.get("level")) >= 6, "level final %d < 6 tras encadenar subidas" % int(_gs.get("level")))
	Engine.time_scale = 1.0
	main.queue_free()
	await process_frame

# --- Deterministic fixed-step simulation (T12, S2/S3) ---------------------------

## The engine runs frozen during the deterministic simulation: time_scale 0
## (delta 0 everywhere) + pause (the engine does not call
## _process/_physics_process on pausable nodes; GameState, which is ALWAYS,
## receives delta 0 and time does not advance). The harness drives the systems
## by hand in tree order (physics then process), only on nodes the engine
## would process (process flag: free pool nodes stay out).
var _sim_meall := {} # Script -> {"_process": bool, "_physics_process": bool}
var _sim_cand_fisica: Array[Node] = []
var _sim_cand_proceso: Array[Node] = []

func _sim_congelar() -> void:
	Engine.time_scale = 0.0
	paused = true

func _sim_descongelar() -> void:
	Engine.time_scale = 1.0
	paused = false

## Recomputes the list of nodes whose script defines _process/_physics_process
## (once per frame; the process flag is filtered per step, so pool nodes
## requested/returned mid-frame are also correct).
func _sim_recompute_nodes() -> void:
	_sim_cand_fisica.clear()
	_sim_cand_proceso.clear()
	_sim_walk(root)

func _sim_walk(n: Node) -> void:
	var s: Script = n.get_script()
	if s != null:
		var info: Dictionary = _sim_meall.get(s, {})
		if info.is_empty():
			info = {"_process": false, "_physics_process": false}
			for m in s.get_script_method_list():
				var name := str(m.get("name"))
				if name == "_process":
					info["_process"] = true
				elif name == "_physics_process":
					info["_physics_process"] = true
			_sim_meall[s] = info
		if info["_physics_process"]:
			_sim_cand_fisica.append(n)
		if info["_process"]:
			_sim_cand_proceso.append(n)
	for h in n.get_children():
		_sim_walk(h)

## One fixed step: physics (Player before its child Arsenal, tree order)
## and process, with constant delta PASO_FIJO. Equivalent to one frame of the
## real game at 60 Hz (one physics tick + one process pass per step).
func _sim_paso() -> void:
	for n in _sim_cand_fisica:
		if n.is_physics_processing():
			n.call("_physics_process", PASO_FIJO)
	for n in _sim_cand_proceso:
		if n.is_processing():
			n.call("_process", PASO_FIJO)

# --- Phase 1, T2: accelerated simulation of a run -----------------------------

## Deterministic fixed-step simulation (T12/S2-S3): the engine runs frozen and
## the harness drives each system by hand with PASO_FIJO (tree order). The
## run development (level, arsenal, kills) no longer depends on the real
## pacing (headless FPS) and is reproducible with SEMILLA_FIJA. The assertions
## are the same as before; only the FPS measurement is removed (it depended
## on real pacing and is not an assertion).
func _simular_run() -> void:
	print("-- Simulación de run (paso fijo determinista %.0f Hz, seed %d) --" % [1.0 / PASO_FIJO, SEMILLA_FIJA])
	var main = load("res://scenes/main.tscn").instantiate()
	# Deterministic match: fixed seed (the world is seeded from it) and
	# direct start (skip_menu: the menu flow is checked separately).
	main.set("run_seed", SEMILLA_FIJA)
	main.set("skip_menu", true)
	# The engine freezes IMMEDIATELY (choose_stage resumes the tree in
	# set_state, that is why it is frozen again after add_child): any
	# engine frame before the fixed step would move the enemies and advance
	# time with the real delta (pacing) and break reproducibility.
	root.add_child(main)
	_sim_congelar()
	await process_frame
	await process_frame
	var player: Node = main.get_node_or_null("Jugador")
	var pool: Node = main.get_node_or_null("Enemigos/Pool")
	_exige(player != null, "main.tscn sin node Jugador")
	_exige(pool != null, "main.tscn sin pool de enemies en Enemigos/Pool")
	if player == null or pool == null:
		_sim_descongelar()
		main.queue_free()
		_gs.call("set_state", 0)
		await process_frame
		return
	# Test hook: the player survives so scan and kills can be measured.
	player.set("invulnerable", true)
	var panel = main.get_node_or_null("PanelNivel")
	var proj_pool: Node = main.get_node_or_null("Proyectiles")
	var total_proy := 0
	var max_proj_active := 0
	if proj_pool != null:
		total_proy = int(proj_pool.get("total"))
	var aceptadas := 0
	# The first engine frame after freezing gives ALWAYS nodes
	# (GameState) a residual delta of real pacing (the heavy add_child
	# frame): time/infection get contaminated with a non-deterministic
	# value. new_run left them at 0 and only that frame touched them:
	# they are re-zeroed so the fixed step starts from a reproducible state.
	_gs.set("time", 0.0)
	_gs.set("infection", 0.0)
	# Manual fixed step (the engine already runs frozen since add_child).
	_sim_recompute_nodes()
	var t0 := Time.get_ticks_msec()
	var max_active := 0
	var pasos := 0
	var limite_pasos := int(float(_gs.get("run_duration")) * 60.0) + 600
	var desbordo := false
	while float(_gs.call("progress_scan")) < 1.0:
		if pasos >= limite_pasos or (Time.get_ticks_msec() - t0) / 1000.0 > LIMITE_PARED_S:
			desbordo = true
			break
		if panel != null and bool(panel.call("is_open")):
			# Test: always accept the first upgrade option.
			panel.call("aceptar_primera_para_prueba")
			aceptadas += 1
			paused = true # close_panel_level reanuda el árbol; se vuelve a congelar
		if not bool(_gs.call("jugando")):
			break # FIN: la run ya no avanza
		for i in PASOS_POR_FRAME:
			_sim_paso()
			pasos += 1
			if pasos >= limite_pasos or not bool(_gs.call("jugando")):
				break
		# The pool is pre-instanced: it must never grow beyond its maximum.
		max_active = maxi(max_active, int(pool.get("active")))
		if max_active > int(pool.get("total")):
			fallos.append("el pool de enemies superó su máximo (%d > %d)" % [max_active, int(pool.get("total"))])
			break
		if proj_pool != null:
			_exige(int(proj_pool.get("total")) == total_proy,
					"el pool de projectiles creció durante la run (%d != %d)" % [int(proj_pool.get("total")), total_proy])
			max_proj_active = maxi(max_proj_active, int(proj_pool.get("active")))
		await process_frame
	_sim_descongelar()
	if desbordo:
		fallos.append("la simulación no terminó en %d pasos fijos (%.0f s reales, scan al %.1f %%)"
				% [limite_pasos, (Time.get_ticks_msec() - t0) / 1000.0, float(_gs.call("progress_scan")) * 100.0])
	var total_pool: int = int(pool.get("total"))
	print("   pasos fijos: %d | time de juego: %.0f s | kills: %d | level: %d | población máx: %d / pool %d | mejoras aceptadas: %d | projectiles máx: %d / pool %d"
			% [pasos, float(_gs.get("time")), int(_gs.get("kills")), int(_gs.get("level")), max_active, total_pool,
				aceptadas, max_proj_active, total_proy])
	_exige(float(_gs.call("progress_scan")) >= 1.0, "el scan no llegó a 100 %")
	_exige(int(_gs.get("kills")) > 0, "el contador de kills no subió durante la run")
	_exige(max_active <= total_pool, "hubo más enemies active (%d) que el pool (%d)" % [max_active, total_pool])
	_exige(bool(_gs.call("ha_terminado")), "la run no terminó en FIN al llegar el scan a 100 %")
	# Phase 2: automatic level-up must leave weapons and passives equipped.
	_exige(aceptadas >= 3, "el panel de level no ofreció/mejoras aceptadas (aceptadas: %d, level: %d)" % [aceptadas, int(_gs.get("level"))])
	_exige(int(_gs.get("level")) >= 5, "la run no subió de level 5 (level final: %d)" % int(_gs.get("level")))
	var arsenal: Node = player.get_node_or_null("Arsenal")
	_exige(arsenal != null, "Jugador sin node Arsenal")
	if arsenal != null:
		var weapons: Array = arsenal.get("weapons")
		var passives: Array = arsenal.get("passives")
		_exige(weapons.size() >= 2, "el arsenal acaba con menos de 2 weapons (%d)" % weapons.size())
		_exige(passives.size() >= 1, "el arsenal acaba sin passives")
		_exige(weapons.size() <= 6 and passives.size() <= 6, "el arsenal superó los límites (weapons %d, passives %d)" % [weapons.size(), passives.size()])
	if proj_pool != null:
		_exige(int(proj_pool.get("total")) == total_proy, "el pool de projectiles cambió de tamaño al final")
		_exige(max_proj_active <= total_proy, "hubo más projectiles active (%d) que el pool (%d)" % [max_proj_active, total_proy])
	main.queue_free()
	await process_frame

# --- Fase 3, T6: enemies nuevos, élites y boss Kernel Corrupto (S1/S2/S9) ----

const ENEMIGOS_FASE3: Array[String] = ["trojan", "popup", "spam", "bug", "ransomware"]
const TODOS_ENEMIGOS_FASE3: Array[String] = ["worm", "trojan", "popup", "spam", "bug", "ransomware"]

## The Worm predates T6: its scene stays in scenes/ (main.tscn uses it).
func _path_escena_enemy(type: String) -> String:
	if type == "worm":
		return "res://scenes/worm.tscn"
	return "res://scenes/enemies/%s.tscn" % type

## Statics: scripts, scenes, sprites, sfx and texts of T6.
func _check_fase3_archivos() -> void:
	for e in TODOS_ENEMIGOS_FASE3:
		_exige(FileAccess.file_exists("res://scripts/enemies/%s.gd" % e), "falta scripts/enemies/%s.gd" % e)
		_exige(ResourceLoader.exists(_path_escena_enemy(e)), "falta %s" % _path_escena_enemy(e))
	for e in ["kernel_corrupt", "boss_projectile"]:
		_exige(FileAccess.file_exists("res://scripts/enemies/%s.gd" % e), "falta scripts/enemies/%s.gd" % e)
		_exige(ResourceLoader.exists("res://scenes/enemies/%s.tscn" % e), "falta scenes/enemies/%s.tscn" % e)
	_exige(FileAccess.file_exists("res://scripts/enemies/enemy_base.gd"), "falta scripts/enemies/enemy_base.gd")
	_exige(FileAccess.file_exists("res://scripts/enemies/test_arena.gd"), "falta scripts/enemies/test_arena.gd")
	_exige(ResourceLoader.exists("res://scenes/enemies/test_arena.tscn"), "falta scenes/enemies/test_arena.tscn")
	# The test arena is development-only: main.tscn must not reference it.
	var main_txt := FileAccess.get_file_as_string("res://scenes/main.tscn")
	_exige(not main_txt.contains("test_arena"), "main.tscn referencia test_arena (sólo desarrollo)")
	# Sprites: walk and death with >= 4 frames per enemy, and own boss frames (S9).
	for e in TODOS_ENEMIGOS_FASE3 + ["kernel_corrupt"]:
		for anim in ["walk", "death"]:
			for i in 4:
				var path := "res://assets/sprites/%s_%s_%d.png" % [e, anim, i]
				_exige(FileAccess.file_exists(path), "falta " + path)
	_exige(FileAccess.file_exists("res://assets/sprites/boss_projectile.png"), "falta assets/sprites/boss_projectile.png")
	# Sfx placeholder nuevos (S9).
	for n in ["aparicion_popup", "explota_popup", "explosion_trojan", "roar_boss", "boss_shot", "crypto_bonus"]:
		_exige(_hay_audio("sfx", n + "_1"), "falta sfx " + n + "_1")
# Names with es/en tr() key (S9).
	var claves := ["ENEMY_WORM", "ENEMY_TROJAN", "ENEMY_POPUP", "ENEMY_SPAM", \
			"ENEMY_BUG", "ENEMY_RANSOMWARE", "BOSS_KERNEL_CORRUPT"]
	TranslationServer.set_locale("es")
	for c in claves:
		_exige(tr(c) != c and tr(c) != "", "falta traducción es de " + c)
	TranslationServer.set_locale("en")
	for c in claves:
		_exige(tr(c) != c and tr(c) != "", "falta traducción en de " + c)
	TranslationServer.set_locale("es")
	# Base stats per enemy (ESTADISTICAS constant): distinct profiles.
	var est := {}
	for e in ENEMIGOS_FASE3:
		var s = null
		if FileAccess.file_exists("res://scripts/enemies/%s.gd" % e):
			s = load("res://scripts/enemies/%s.gd" % e)
		if s == null:
			continue
		var mapa: Dictionary = s.get_script_constant_map()
		_exige(mapa.has("ESTADISTICAS"), "%s.gd sin constante ESTADISTICAS" % e)
		if mapa.has("ESTADISTICAS"):
			est[e] = mapa["ESTADISTICAS"]
			for campo in ["health", "speed", "dano_contacto"]:
				_exige(est[e].has(campo), "%s.gd: ESTADISTICAS sin %s" % [e, campo])
	if est.size() == ENEMIGOS_FASE3.size():
		var max_health := ""
		var health_min := ""
		var vel_max := ""
		for e in est:
			if max_health == "" or float(est[e]["health"]) > float(est[max_health]["health"]):
				max_health = e
			if health_min == "" or float(est[e]["health"]) < float(est[health_min]["health"]):
				health_min = e
			if vel_max == "" or float(est[e]["speed"]) > float(est[vel_max]["speed"]):
				vel_max = e
		_exige(max_health == "trojan", "el tanque de health no es trojan (%s)" % max_health)
		_exige(vel_max == "spam" and health_min == "spam", \
				"el enjambre rápido no es spam (speed máx: %s, health mín: %s)" % [vel_max, health_min])
		_exige(float(est["trojan"]["speed"]) < float(est["popup"]["speed"]), \
				"trojan no es más lento que popup")

## Common API of EnemyBase and behavior of the 6 enemies (worm included).
func _check_fase3_api() -> void:
	var base = null
	if FileAccess.file_exists("res://scripts/enemies/enemy_base.gd"):
		base = load("res://scripts/enemies/enemy_base.gd")
	_exige(base != null, "no se pudo cargar enemy_base.gd")
	var mult_elite := 8.0
	if base != null:
		mult_elite = float(base.get_script_constant_map().get("ELITE_HEALTH_MULT", 8.0))
	# All enemies inherit directly from EnemyBase.
	for e in TODOS_ENEMIGOS_FASE3:
		var s = null
		if FileAccess.file_exists("res://scripts/enemies/%s.gd" % e):
			s = load("res://scripts/enemies/%s.gd" % e)
		_exige(s != null and s.get_base_script() == base, "%s.gd no hereda directamente de EnemyBase" % e)
	# The common API is checked on an instance (has_method/has_signal do not
	# resolve script methods from the Script resource).
	var muestra: Node2D = null
	if ResourceLoader.exists(_path_escena_enemy("worm")):
		muestra = load(_path_escena_enemy("worm")).instantiate()
		root.add_child(muestra)
		await process_frame
	if muestra != null:
		for m in ["reset", "morir", "esta_muerto", "receive_dano", "aturdir", "reseed", "iniciar", "apply_elite"]:
			_exige(muestra.has_method(m), "EnemyBase sin método %s" % m)
		_exige(muestra.has_signal("death"), "EnemyBase sin señal death(type, posicion, es_elite)")
		muestra.queue_free()
		await process_frame
	# The run must be in course for the enemies to be processed.
	_gs.call("new_run", -1)
	var grid = load("res://scripts/systems/spatial_grid.gd").new()
	root.add_child(grid)
	var objetivo := Node2D.new()
	objetivo.global_position = Vector2(90.0, 160.0)
	root.add_child(objetivo)
	# Player stub (group "player") for the Popup explosion.
	var stub_script := GDScript.new()
	stub_script.source_code = "extends Node2D\nvar dano_recibido := 0.0\nfunc receive_dano(cantidad: float) -> void:\n\tdano_recibido += cantidad\n"
	stub_script.reload()
	var stub := Node2D.new()
	stub.set_script(stub_script)
	stub.global_position = Vector2(90.0, 160.0)
	stub.add_to_group("player")
	root.add_child(stub)
	for e in TODOS_ENEMIGOS_FASE3:
		await _check_enemy(e, base, mult_elite, grid, objetivo, stub)
	# Cleanup: no test node survives the check.
	grid.queue_free()
	objetivo.queue_free()
	stub.queue_free()
	await process_frame

func _check_enemy(type: String, base, mult_elite: float, grid: Node, objetivo: Node2D, stub: Node) -> void:
	if not ResourceLoader.exists(_path_escena_enemy(type)):
		return # ya reportado como falta
	var escena = load(_path_escena_enemy(type))
	var pool = load("res://scripts/systems/node_pool.gd").new()
	pool.escena = escena
	pool.tamano = 4
	root.add_child(pool)
	await process_frame
	var n: Node2D = pool.request()
	_exige(n != null, "%s: el pool no devolvió node" % type)
	if n == null:
		pool.queue_free()
		await process_frame
		return
	# Animations with >= 4 frames (walk and death).
	var sprite: AnimatedSprite2D = n.get("_sprite")
	_exige(sprite != null and sprite.sprite_frames != null, "%s sin Sprite/SpriteFrames" % type)
	if sprite != null and sprite.sprite_frames != null:
		_exige(sprite.sprite_frames.get_frame_count("walk") >= 4, "%s: walk con < 4 frames" % type)
		_exige(sprite.sprite_frames.get_frame_count("death") >= 4, "%s: death con < 4 frames" % type)
	# Reset (common pool API) and register in the spatial grid.
	var stats := {
		"health": 100.0, "speed": 40.0, "dano_contacto": 10.0,
		"grid": grid, "player": objetivo, "pool": pool,
	}
	n.call("reset", Vector2(40.0, 40.0), stats)
	_exige(not bool(n.call("esta_muerto")), "%s: esta_muerto() == true tras reset" % type)
	_exige(float(n.get("health")) > 0.0, "%s: health <= 0 tras reset" % type)
	var cerca: Array = grid.consultar_circulo(n.global_position, 6.0)
	_exige(cerca.has(n), "%s: no registrado en la rejilla tras reset" % type)
	# Specific behaviors (with the node still alive).
	if type == "popup":
		await _check_cycle_popup(n)
	if type == "bug":
		await _check_zigzag_bug(n, objetivo)
	# Muerte: señal death(type, posicion, es_elite) y esta_muerto().
	var senal: Array = []
	if n.has_signal("death"):
		n.connect("death", func(t: String, p: Vector2, elite: bool) -> void: senal.append([t, p, elite]))
	var antes_dano := float(stub.get("dano_recibido"))
	if type == "popup":
		n.global_position = stub.global_position + Vector2(10.0, 0.0)
	# Generous lethal damage: the elite ransomware starts with health x8.
	var dano_letal := float(n.get("health")) * 10.0 + 100.0
	var murio := bool(n.call("receive_dano", dano_letal))
	_exige(murio, "%s: receive_dano(%d) no devolvió true al matar" % [type, int(dano_letal)])
	_exige(bool(n.call("esta_muerto")), "%s: esta_muerto() == false tras morir" % type)
	_exige(senal.size() == 1, "%s: la señal death no se emitió (%d veces)" % [type, senal.size()])
	if senal.size() == 1:
		_exige(str(senal[0][0]) == type, "%s: death emitió el type '%s'" % [type, senal[0][0]])
		_exige((senal[0][1] as Vector2).distance_to(n.global_position) < 1.0,
				"%s: death no emitió la posición" % type)
		_exige(bool(senal[0][2]) == bool(n.get("es_elite")), "%s: death emitió es_elite incoherente" % type)
	# Popup: on death it explodes in small area damage (nearby player).
	if type == "popup":
		_exige(float(stub.get("dano_recibido")) - antes_dano >= 8.0, \
				"popup: la explosión no dañó al player cercano (daño %.1f)" % (float(stub.get("dano_recibido")) - antes_dano))
	# Elite flags (T7 minibosses): health x8, scale 1.5, restorable.
	# Ransomware is elite by default: for it, apply_elite is idempotent.
	var n2: Node2D = pool.request()
	if n2 != null:
		n2.call("reset", Vector2(60.0, 40.0), stats.duplicate())
		var health_before := float(n2.get("health"))
		if type == "ransomware":
			# Elite by default: health x8 already at reset; apply_elite is idempotent.
			_exige(bool(n2.get("es_elite")), "ransomware: no es élite por defecto")
			_exige(is_equal_approx(health_before, 100.0 * mult_elite), \
				"ransomware: la health de élite no es x%.0f (%.1f)" % [mult_elite, health_before])
			n2.call("apply_elite")
			_exige(is_equal_approx(float(n2.get("health")), health_before), \
				"ransomware: apply_elite() no es idempotente (%.1f -> %.1f)" % [health_before, float(n2.get("health"))])
		else:
			_exige(not bool(n2.get("es_elite")), "%s: salió élite sin request_it" % type)
			_exige(is_equal_approx(health_before, 100.0), "%s: health tras reset != 100 (%.1f)" % [type, health_before])
			n2.call("apply_elite")
			_exige(bool(n2.get("es_elite")), "%s: apply_elite() no marcó es_elite" % type)
			_exige(is_equal_approx(float(n2.get("health")), health_before * mult_elite), \
				"%s: élite no multiplicó la health (%.1f -> %.1f, esperado x%.0f)" \
				% [type, health_before, float(n2.get("health")), mult_elite])
		_exige(n2.scale == Vector2(1.5, 1.5), "%s: élite sin escala 1.5 (%s)" % [type, n2.scale])
		if type != "ransomware":
			# Reset without elite restores the normal state (flags and scale).
			n2.call("reset", Vector2(60.0, 40.0), stats.duplicate())
			_exige(not bool(n2.get("es_elite")) and n2.scale == Vector2.ONE \
					and is_equal_approx(float(n2.get("health")), 100.0), \
					"%s: reset no restauró el estado no élite" % type)
		grid.call("remove", n2) # sin referencias colgantes en la rejilla
	# Ransomware: bonus signal (crypto-bits/chest for T7) on death.
	if type == "ransomware":
		var n3: Node2D = pool.request()
		if n3 != null:
			n3.call("reset", Vector2(60.0, 60.0), stats.duplicate())
			_exige(n3.has_signal("bonus_soltado"), "ransomware sin señal bonus_soltado")
			var bonus: Array = []
			if n3.has_signal("bonus_soltado"):
				n3.connect("bonus_soltado", func(p: Vector2) -> void: bonus.append(p))
			n3.call("receive_dano", 99999.0)
			_exige(bonus.size() == 1, "ransomware: bonus_soltado no se emitió al morir")
			grid.call("remove", n3)
		pool.return_(n3)
	grid.call("remove", n)
	pool.queue_free()
	await process_frame

## Popup: appears/disappears cyclically (visible + in grid / ghost +
## out of grid). Legibility (bugfix playtest2 S2): the hidden phase never
## is invisible — it is a semitransparent ghost (alpha <= 0.5).
func _check_cycle_popup(n: Node2D) -> void:
	var sprite: AnimatedSprite2D = n.get("_sprite")
	if sprite == null:
		return
	var grid: Node = n.get("_grid")
	Engine.time_scale = 30.0
	var visto := false
	var hidden := false
	for i in 40:
		await process_frame
		var en_grid: bool = grid != null and grid.consultar_circulo(n.global_position, 6.0).has(n)
		if sprite.visible and en_grid:
			visto = true
		if sprite.visible and not en_grid and sprite.modulate.a <= 0.5:
			hidden = true
	Engine.time_scale = 1.0
	_exige(visto and hidden, \
			"popup: no alternó aparición/desaparición (visto=%s, hidden=%s)" % [visto, hidden])

## Bug: erratic zigzag — the travelled path must be longer than the straight line.
func _check_zigzag_bug(n: Node2D, objetivo: Node2D) -> void:
	n.global_position = objetivo.global_position + Vector2(120.0, 0.0)
	Engine.time_scale = 5.0
	var p0: Vector2 = n.global_position
	var camino := 0.0
	var anterior: Vector2 = p0
	for i in 30:
		await process_frame
		var p: Vector2 = n.global_position
		camino += p.distance_to(anterior)
		anterior = p
	Engine.time_scale = 1.0
	var recta := p0.distance_to(anterior)
	_exige(camino >= recta * 1.15, \
			"bug: sin zigzag perceptible (camino %.1f px, recta %.1f px)" % [camino, recta])

## Corrupt Kernel boss: health/signals for the bar (T7), phases by % of health,
## pooled projectiles (the pool does not grow) and death with sequence.
func _check_fase3_boss() -> void:
	if not ResourceLoader.exists("res://scenes/enemies/kernel_corrupt.tscn"):
		return # ya reportado como falta
	var escena = load("res://scenes/enemies/kernel_corrupt.tscn")
	var boss: Node2D = escena.instantiate()
	root.add_child(boss)
	await process_frame
	# Fields and signals for the boss bar (provided by T7).
	_exige(boss.has_signal("health_changed"), "boss sin señal health_changed")
	_exige(boss.has_signal("fase_cambiada"), "boss sin señal fase_cambiada")
	_exige(boss.has_signal("boss_dead"), "boss sin señal boss_dead")
	_exige(float(boss.get("max_health")) > 0.0, "boss sin max_health > 0")
	_exige(boss.has_method("esta_muerto"), "boss sin esta_muerto()")
	var mapa: Dictionary = boss.get_script().get_script_constant_map()
	_exige(mapa.has("UMBRAL_FASE2") and mapa.has("UMBRAL_FASE3"), "boss sin umbrales de fase (>= 2 fases)")
	if not mapa.has("UMBRAL_FASE2") or not mapa.has("UMBRAL_FASE3"):
		boss.queue_free()
		await process_frame
		return
	# Own projectile pool (no instantiate in hot paths).
	var pool_proj = boss.get_node_or_null("PoolProyectiles")
	_exige(pool_proj != null, "boss sin node PoolProyectiles")
	if pool_proj == null:
		boss.queue_free()
		await process_frame
		return
	var total_antes := int(pool_proj.get("total"))
	_exige(total_antes > 0, "PoolProyectiles del boss vacío")
	var grid = load("res://scripts/systems/spatial_grid.gd").new()
	root.add_child(grid)
	var objetivo := Node2D.new()
	objetivo.global_position = Vector2(90.0, 200.0)
	root.add_child(objetivo)
	boss.call("reset", Vector2(90.0, 60.0), {"grid": grid, "player": objetivo})
	_exige(int(boss.get("fase")) == 1, "boss: la fase inicial no es 1")
	# Phases by % of health: simulated damage -> phase change with signal.
	var fases: Array = []
	if boss.has_signal("fase_cambiada"):
		boss.connect("fase_cambiada", func(f: int) -> void: fases.append(f))
	var vm := float(boss.get("max_health"))
	var u2 := float(mapa["UMBRAL_FASE2"])
	var u3 := float(mapa["UMBRAL_FASE3"])
	boss.call("receive_dano", vm * (1.0 - u2) + 5.0)
	_exige(int(boss.get("fase")) == 2, "boss: no cambió a fase 2 al pasar del umbral %.2f" % u2)
	boss.call("receive_dano", vm * (u2 - u3) + 5.0)
	_exige(int(boss.get("fase")) == 3, "boss: no cambió a fase 3 al pasar del umbral %.2f" % u3)
	_exige(fases.size() == 2 and int(fases[0]) == 2 and int(fases[1]) == 3, \
			"boss: fase_cambiada emitió %s (esperaba [2, 3])" % JSON.stringify(fases))
	# Attacks in phase 3: projectiles come from the internal pool and the pool does not grow.
	var boss_dead: Array = []
	if boss.has_signal("boss_dead"):
		boss.connect("boss_dead", func(p: Vector2) -> void: boss_dead.append(p))
	var max_active := 0
	Engine.time_scale = 40.0
	for i in 120:
		await process_frame
		max_active = maxi(max_active, int(pool_proj.get("active")))
	Engine.time_scale = 1.0
	_exige(max_active > 0, "boss: no disparó projectiles en fase 3")
	_exige(int(pool_proj.get("total")) == total_antes, \
			"el pool de projectiles del boss creció (%d != %d)" % [int(pool_proj.get("total")), total_antes])
	# Death with sequence: boss_dead signal and dead state.
	boss.call("receive_dano", vm * 3.0)
	Engine.time_scale = 40.0
	for i in 60:
		await process_frame
		if not boss_dead.is_empty():
			break
	Engine.time_scale = 1.0
	_exige(not boss_dead.is_empty(), "boss: no emitió boss_dead tras morir")
	_exige(bool(boss.call("esta_muerto")), "boss: esta_muerto() == false tras morir")
	_exige(int(pool_proj.get("total")) == total_antes, \
			"el pool de projectiles del boss cambió durante la death")
	grid.queue_free()
	objetivo.queue_free()
	boss.queue_free()
	await process_frame

func _check_fase3_t6() -> void:
	print("-- T6: enemies, élites y boss Kernel Corrupto (S1/S2/S9-parcial) --")
	_check_fase3_archivos()
	await _check_fase3_api()
	await _check_fase3_boss()

# --- Phase 3, T7: StageData, table spawner, flow and results (S6/S7/S8) --------

const ETAPAS_RUTAS: Array[String] = [
	"res://resources/stages/placa_base.tres",
	"res://resources/stages/disco_duro.tres",
	"res://resources/stages/nube.tres",
	"res://resources/stages/placa_base_corrupta.tres",
	"res://resources/stages/nucleo.tres",
]

func _check_fase3_t7() -> void:
	print("-- T7: StageData, spawner por tabla, flujo completo (S6/S7/S8) --")
	_check_stage_data()
	await _check_spawner_tabla()
	await _check_flujo_ui()
	_check_save_progreso()
	await _check_bar_boss()

## (S6) The 5 stage .tres: valid StageData, segments covering the duration,
## roster only with existing types and Corrupt Kernel boss in the core.
func _check_stage_data() -> void:
	var sd_script = null
	if FileAccess.file_exists("res://scripts/systems/stage_data.gd"):
		sd_script = load("res://scripts/systems/stage_data.gd")
	_exige(sd_script != null, "falta scripts/systems/stage_data.gd (class_name StageData)")
	if sd_script != null:
		var proto: Resource = sd_script.new()
		_exige(proto is Resource, "StageData no extiende Resource")
	var claves_names: Array[String] = []
	for path in ETAPAS_RUTAS:
		_exige(FileAccess.file_exists(path.replace("res://", "res://")), "falta " + path)
		var sd = null
		if ResourceLoader.exists(path):
			sd = load(path)
		_exige(sd != null, "no se pudo cargar " + path)
		if sd == null:
			continue
		if sd_script != null:
			_exige(sd.get_script() == sd_script, path + " no usa el script StageData")
		var name := str(sd.get("name_clave"))
		_exige(name != "", path + ": name_clave vacío")
		if name != "":
			claves_names.append(name)
		var dur := float(sd.get("duracion_segundos"))
		_exige(dur >= 480.0 and dur <= 600.0, "%s: duracion_segundos %f fuera de 480-600" % [path, dur])
		var tileset := str(sd.get("path_tileset"))
		_exige(tileset != "" and FileAccess.file_exists(tileset), "%s: path_tileset inexistente (%s)" % [path, tileset])
		# Segments: not empty, increasing, with valid roster/density/interval.
		var tramos: Array = sd.get("tramos")
		_exige(tramos.size() >= 3, "%s: menos de 3 tramos (%d)" % [path, tramos.size()])
		if tramos.is_empty():
			continue
		var prev := -1
		for t in tramos:
			var m := int(t.get("minuto_desde", -1))
			_exige(m > prev, "%s: minuto_desde no creciente" % path)
			prev = m
			var roster: Array = t.get("roster", [])
			_exige(not roster.is_empty(), "%s: tramo %d sin roster" % [path, m])
			for r in roster:
				_exige(TODOS_ENEMIGOS_FASE3.has(str(r.get("type", ""))), \
						"%s: type %s fuera del catálogo de enemies" % [path, str(r.get("type", ""))])
				_exige(float(r.get("peso", 0.0)) > 0.0, "%s: peso <= 0 en el roster" % path)
				_exige(int(r.get("cantidad_lote", 0)) >= 1, "%s: cantidad_lote < 1 en el roster" % path)
				_exige(typeof(r.get("elite", false)) == TYPE_BOOL, "%s: elite no es bool en el roster" % path)
			_exige(float(t.get("densidad_min", 0.0)) > 0.0, "%s: densidad_min <= 0" % path)
			_exige(float(t.get("intervalo_spawn", 0.0)) > 0.0, "%s: intervalo_spawn <= 0" % path)
			_exige(t.get("events", null) is Array, "%s: events no es Array" % path)
			var mb = t.get("miniboss", null)
			if mb != null:
				_exige(mb is Dictionary and not (mb as Dictionary).is_empty(), "%s: miniboss mal formado" % path)
				if mb is Dictionary:
					_exige(TODOS_ENEMIGOS_FASE3.has(str(mb.get("type", ""))), \
							"%s: miniboss con type %s inválido" % [path, str(mb.get("type", ""))])
		# Duration coverage: the first segment starts at 0 and the last
		# begins before the stage ends.
		_exige(int(tramos[0].get("minuto_desde", -1)) == 0, "%s: el primer tramo no starts en el minuto 0" % path)
		_exige(float(tramos[tramos.size() - 1].get("minuto_desde", 0.0)) * 60.0 < dur, \
				"%s: los tramos no cubren la duración (%.0f s)" % [path, dur])
		# Boss: only the core (Corrupt Kernel at the end).
		var boss = sd.get("boss")
		if boss == null:
			boss = {}
		var es_nucleo := path.ends_with("nucleo.tres")
		if es_nucleo:
			_exige(not boss.is_empty(), "nucleo: falta el boss programado")
			_exige(str(boss.get("escena", "")) == "res://scenes/enemies/kernel_corrupt.tscn", \
					"nucleo: el boss no es kernel_corrupt (%s)" % str(boss.get("escena", "")))
			var mmin := float(boss.get("minuto", 0.0))
			_exige(mmin > 0.0 and mmin * 60.0 < dur, "nucleo: minuto del boss fuera de la duración")
		else:
			_exige(boss.is_empty(), "%s: sólo el núcleo debe tener boss" % path)
		# Resource's own validation.
		if sd.has_method("validate"):
			var problemas: Array = sd.call("validate")
			_exige(problemas.is_empty(), "%s: validate() reportó %s" % [path, JSON.stringify(problemas)])
		else:
			_exige(false, path + ": StageData sin validate()")
	# Stage names with tr() key resolved in es and en.
	for name in claves_names:
		TranslationServer.set_locale("es")
		_exige(tr(name) != name and tr(name) != "", "falta traducción es de " + name)
		TranslationServer.set_locale("en")
		_exige(tr(name) != name and tr(name) != "", "falta traducción en de " + name)
	TranslationServer.set_locale("es")

## (S7) The spawner respects the table: fixed seed, segment per minute, roster with
## weights, scheduled miniboss and minimum density; the pool covers the 6 types and
## no crece.
func _check_spawner_tabla() -> void:
	var spawner_path := "res://scripts/systems/spawner.gd"
	var pools_path := "res://scripts/systems/enemy_pools.gd"
	_exige(FileAccess.file_exists("res://" + pools_path.trim_prefix("res://")), "falta " + pools_path)
	if not (ResourceLoader.exists(spawner_path) and ResourceLoader.exists(pools_path)):
		return # ya reportado como falta
	_gs.call("set_state", 0) # MENU: el arnés controla el estado a mano
	var pools = load(pools_path).new()
	root.add_child(pools)
	await process_frame
	var types: Array = pools.call("types") if pools.has_method("types") else []
	for e in TODOS_ENEMIGOS_FASE3:
		_exige(types.has(e), "el pool de enemies no cubre el type %s" % e)
	var grid = load("res://scripts/systems/spatial_grid.gd").new()
	root.add_child(grid)
	var player := Node2D.new()
	player.global_position = Vector2(90.0, 160.0)
	root.add_child(player)
	var spawner = load(spawner_path).new()
	root.add_child(spawner)
	await process_frame
	_exige(spawner.has_method("set_stage"), "el spawner no has set_stage(stage)")
	_exige(spawner.has_method("types_spawnidos"), "el spawner no expone types_spawnidos() (depuración/comprobación)")
	if not spawner.has_method("set_stage"):
		for n in [spawner, pools, grid, player]:
			n.queue_free()
		await process_frame
		return
	spawner.call("configurar", pools, grid, player)
	var stage = load(ETAPAS_RUTAS[0])
	spawner.call("set_stage", stage)
	_gs.call("new_run", 4242)
	spawner.call("reseed", 777) # seed fija del arnés: simulación determinista
	var mini: Array = []
	if spawner.has_signal("miniboss_spawn"):
		spawner.connect("miniboss_spawn", func(n: Node) -> void: mini.append(n))
	var delta := 1.0 / 30.0
	# (a) First minute of placa_base: only worms (roster of segment 0).
	for i in range(int(60.0 / delta)):
		_gs.set("time", float(i) * delta)
		spawner.call("_process", delta)
	var vistos := {}
	for t in spawner.call("types_spawnidos"):
		vistos[str(t)] = true
	_exige(not vistos.is_empty(), "el spawner no spawnió nada en el primer minuto")
	for t in vistos:
		_exige(t == "worm", "el tramo 0 de placa_base spawnió %s (esperaba sólo worm)" % t)
	# (b) Scheduled miniboss: elite ransomware at minute 4.
	var spawnado_mb := false
	_gs.set("time", 4.0 * 60.0 + 0.5)
	for i in 30:
		spawner.call("_process", delta)
		if not mini.is_empty():
			spawnado_mb = true
			break
	_exige(spawnado_mb, "el spawner no spawnó el miniboss (ransomware) en el minuto 4")
	if not mini.is_empty():
		_exige(str(mini[0].get("type")) == "ransomware", "miniboss inesperado: %s" % str(mini[0].get("type")))
		_exige(bool(mini[0].get("es_elite")), "el miniboss no es élite")
	# (c) Rest of the stage: minimum density, complete roster and no alien types.
	# (The miniboss ransomware is also expected: it is in no roster.)
	var union := {}
	for t in stage.get("tramos"):
		for r in t.get("roster", []):
			union[str(r.get("type"))] = true
		var mb_esperado = t.get("miniboss", null)
		if mb_esperado != null:
			union[str(mb_esperado.get("type"))] = true
	for i in range(int((480.0 - 241.0) / delta)):
		_gs.set("time", 241.0 + float(i) * delta)
		spawner.call("_process", delta)
	for t in spawner.call("types_spawnidos"):
		_exige(union.has(str(t)), "el spawner spawnió %s fuera de la tabla de placa_base" % str(t))
		vistos[str(t)] = true
	for e in union:
		_exige(vistos.has(e), "el type %s de la tabla nunca apareció en 480 s" % e)
	var active := int(pools.get("active"))
	var total_pool := int(pools.get("total"))
	_exige(active > 0 and active <= total_pool, "población fuera de rango (%d/%d)" % [active, total_pool])
	_exige(active >= 30, "la densidad mínima no se respetó (active %d al final)" % active)
	# (d) Scheduled boss: core, Corrupt Kernel at minute 7.
	spawner.call("set_stage", load(ETAPAS_RUTAS[4]))
	var bosses: Array = []
	if spawner.has_signal("boss_spawn"):
		spawner.connect("boss_spawn", func(n: Node) -> void: bosses.append(n))
	_gs.set("time", 6.0 * 60.0)
	for i in 30:
		spawner.call("_process", delta)
	_exige(bosses.is_empty(), "el boss apareció antes de su minuto programado")
	_gs.set("time", 7.0 * 60.0 + 0.5)
	for i in 30:
		spawner.call("_process", delta)
		if not bosses.is_empty():
			break
	_exige(not bosses.is_empty(), "el boss Kernel Corrupto no apareció en el minuto 7 de núcleo")
	if not bosses.is_empty():
		_exige(float(bosses[0].get("max_health")) > 0.0, "el boss spawnido no has max_health")
		bosses[0].queue_free()
	# Harness cleanup.
	_gs.call("set_state", 0)
	for n in [spawner, pools, grid, player]:
		n.queue_free()
	await process_frame

## (S8) Flujo headless: menú → selección → run → results, instanciables
## and navigable by signal; main.tscn starts with the menu unless a test hook.
func _check_flujo_ui() -> void:
	for r in ["scenes/ui/menu.tscn", "scenes/ui/stage_select.tscn", "scenes/ui/results.tscn",
			"scripts/ui/menu.gd", "scripts/ui/stage_select.gd", "scripts/ui/results.gd"]:
		_exige(ResourceLoader.exists("res://" + r), "falta " + r)
	if not ResourceLoader.exists("res://scenes/ui/menu.tscn"):
		return # ya reportado como falta
	# (a) Menu: signals + buttons (Quit is not pressed: it would close the process).
	var menu = load("res://scenes/ui/menu.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	for s in ["jugar_solicitado", "options_solicitado", "salir_solicitado"]:
		_exige(menu.has_signal(s), "menu sin señal %s" % s)
	var jugadas: Array = []
	menu.connect("jugar_solicitado", func() -> void: jugadas.append(true))
	var play_button: Button = menu.get_node_or_null("%PlayButton") as Button
	_exige(play_button is Button, "menu sin %PlayButton")
	if play_button is Button:
		play_button.emit_signal("pressed")
		_exige(jugadas.size() == 1, "menú: Jugar no emitió jugar_solicitado")
	var opts: Array = []
	menu.connect("options_solicitado", func() -> void: opts.append(true))
	var options_button: Button = menu.get_node_or_null("%OptionsButton") as Button
	if options_button is Button:
		options_button.emit_signal("pressed")
		_exige(opts.size() == 1, "menú: Opciones no emitió options_solicitado")
	menu.queue_free()
	await process_frame
	# (b) Stage selection: 5 cards, progressive blocking by SaveManager.
	if ResourceLoader.exists("res://scenes/ui/stage_select.tscn"):
		var sm: Node = root.get_node_or_null("SaveManager")
		_exige(sm != null, "autoload SaveManager no accesible")
		var save_snapshot: Dictionary = sm.get("data").duplicate(true)
		sm.get("data")["stage_unlocked"] = [true, false, false, false, false]
		sm.get("data")["best_result"] = [[], [], [], [], []]
		var sel = load("res://scenes/ui/stage_select.tscn").instantiate()
		root.add_child(sel)
		await process_frame
		_exige(sel.has_signal("stage_chosen"), "selección sin señal stage_chosen")
		_exige(sel.has_signal("volver_solicitado"), "selección sin señal volver_solicitado")
		var elegidas: Array = []
		sel.connect("stage_chosen", func(i: int) -> void: elegidas.append(i))
		var container: Node = sel.get_node_or_null("%Tarjetas")
		_exige(container != null, "selección sin %Tarjetas")
		if container != null:
			_exige(container.get_child_count() == 5, "la selección no muestra 5 cards (%d)" % container.get_child_count())
			var c0: Button = container.get_child(0) as Button
			var c1: Button = container.get_child(1) as Button
			_exige(c0 != null and not c0.disabled, "la stage 1 debería estar desbloqueada por defecto")
			_exige(c1 != null and c1.disabled, "la stage 2 no debería estar bloqueada por defecto")
			if c1 != null:
				c1.emit_signal("pressed")
				_exige(elegidas.is_empty(), "una card bloqueada emitió stage_chosen")
			if c0 != null:
				c0.emit_signal("pressed")
				_exige(elegidas.size() == 1 and int(elegidas[0]) == 0, \
						"la card desbloqueada no emitió stage_chosen(0) (%s)" % JSON.stringify(elegidas))
		# Best result visible on the card.
		sm.call("register_result", 0, {"kills": 12, "time_sec": 100.0, "level": 3, "victoria": true, "crypto": 5})
		var sel2 = load("res://scenes/ui/stage_select.tscn").instantiate()
		root.add_child(sel2)
		await process_frame
		var cont2: Node = sel2.get_node_or_null("%Tarjetas")
		if cont2 != null and cont2.get_child_count() >= 1:
			var text: String = (cont2.get_child(0) as Button).text
			_exige(text.contains("12"), "la card no muestra el mejor result (%s)" % text)
		sel.queue_free()
		sel2.queue_free()
		sm.set("data", save_snapshot)
		sm.call("save_data")
		await process_frame
	# (c) Results: statistics and buttons by signal.
	if ResourceLoader.exists("res://scenes/ui/results.tscn"):
		var res = load("res://scenes/ui/results.tscn").instantiate()
		root.add_child(res)
		await process_frame
		for s in ["siguiente_solicitado", "retry_solicitado", "menu_solicitado"]:
			_exige(res.has_signal(s), "results sin señal %s" % s)
		_exige(res.has_method("configurar"), "results sin configurar(data)")
		res.call("configurar", {"gano": true, "stage": 0, "time": 245.0, "kills": 42,
				"level": 6, "crypto": 120, "hay_siguiente": true})
		var kills_lbl: Label = res.get_node_or_null("%KillsLabel")
		_exige(kills_lbl != null and str(kills_lbl.text).contains("42"), \
				"results: las kills no se muestran (%s)" % (kills_lbl.text if kills_lbl != null else "sin node"))
		var sig_ui: Array = []
		res.connect("retry_solicitado", func() -> void: sig_ui.append("r"))
		res.connect("menu_solicitado", func() -> void: sig_ui.append("m"))
		var br: Button = res.get_node_or_null("%BotonReintentar")
		var bm: Button = res.get_node_or_null("%BotonMenu")
		if br is Button:
			br.emit_signal("pressed")
		if bm is Button:
			bm.emit_signal("pressed")
		_exige(sig_ui.size() == 2 and sig_ui[0] == "r" and sig_ui[1] == "m", \
				"results: los buttons no emitieron sus señales (%s)" % JSON.stringify(sig_ui))
		# Without next stage (last stage): the button must not stay actionable.
		res.call("configurar", {"gano": true, "stage": 4, "time": 300.0, "kills": 50,
				"level": 7, "crypto": 200, "hay_siguiente": false})
		var bs: Button = res.get_node_or_null("%BotonSiguiente")
		_exige(bs != null and (not bs.visible or bs.disabled), \
				"sin stage siguiente, el botón Siguiente no debe quedar accionable")
		res.queue_free()
		await process_frame
	# (d) main.tscn as entry: without skip_menu it shows the menu and choose_stage
	# starts the run with its StageData.
	_gs.call("set_state", 0)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	_exige(int(_gs.get("state")) == 0, "main sin skip_menu debería quedar en el menú (MENU)")
	var flujo: Node = main.get_node_or_null("Flujo")
	_exige(flujo != null and flujo.get_child_count() > 0, "main sin la capa Flujo con el menú cargado")
	_exige(main.has_method("choose_stage"), "main sin choose_stage(index)")
	main.call("choose_stage", 0)
	await process_frame
	_exige(bool(_gs.call("jugando")), "choose_stage(0) no inició la run")
	var spawner_main: Node = main.get_node_or_null("Spawner")
	if spawner_main != null:
		var stage_active = spawner_main.get("stage")
		_exige(stage_active != null, "el spawner de la run no recibió su StageData")
		if stage_active != null:
			_exige(str(stage_active.get("name_clave")) == "STAGE_PLACA_BASE", \
					"la stage activa no es placa_base (%s)" % str(stage_active.get("name_clave")))
	main.queue_free()
	await process_frame

## (S8) Progreso persistente: crypto-bits, desbloqueo progresivo y mejor
## results survive save/load in user:// (with state restoration).
func _check_save_progreso() -> void:
	var sm: Node = root.get_node_or_null("SaveManager")
	_exige(sm != null, "autoload SaveManager no accesible")
	for m in ["get_crypto_bits", "add_crypto_bits", "stage_unlocked", "unlock_stage",
			"get_best_result", "register_result"]:
		_exige(sm.has_method(m), "SaveManager sin %s()" % m)
		if not sm.has_method(m):
			return
	var snapshot: Dictionary = sm.get("data").duplicate(true)
	# Cripto-bits: acumula y persiste.
	var antes: int = int(sm.call("get_crypto_bits"))
	sm.call("add_crypto_bits", 37)
	_exige(int(sm.call("get_crypto_bits")) == antes + 37, "crypto-bits: la suma no quedó en memoria")
	sm.call("save_data")
	sm.call("load_data")
	_exige(int(sm.call("get_crypto_bits")) == antes + 37, "crypto-bits: no persistió en user://")
	# Desbloqueo progresivo.
	sm.get("data")["stage_unlocked"] = [true, false, false, false, false]
	sm.call("unlock_stage", 2)
	_exige(bool(sm.call("stage_unlocked", 2)), "el desbloqueo de stage no quedó en memoria")
	sm.call("save_data")
	sm.call("load_data")
	_exige(bool(sm.call("stage_unlocked", 2)), "el desbloqueo de stage no persistió")
	_exige(not bool(sm.call("stage_unlocked", 3)), "se desbloqueó una stage vecina por error")
	# Best result: keeps the best of each stage.
	sm.get("data")["best_result"] = [[], [], [], [], []]
	sm.call("register_result", 0, {"kills": 10, "time_sec": 100.0, "level": 3, "victoria": true, "crypto": 5})
	sm.call("register_result", 0, {"kills": 5, "time_sec": 50.0, "level": 2, "victoria": false, "crypto": 1})
	var mejor: Array = sm.call("get_best_result", 0)
	_exige(mejor.size() >= 4 and int(mejor[0]) == 10, "mejor result: no conservó el mejor (%s)" % JSON.stringify(mejor))
	sm.call("register_result", 0, {"kills": 20, "time_sec": 90.0, "level": 4, "victoria": true, "crypto": 9})
	mejor = sm.call("get_best_result", 0)
	_exige(mejor.size() >= 4 and int(mejor[0]) == 20, "mejor result: no actualizó con uno mejor (%s)" % JSON.stringify(mejor))
	# Restoration of the original state.
	sm.set("data", snapshot)
	sm.call("save_data")

## (S8) The HUD boss bar reflects the boss health (simulated damage) and the
## elite label appears on minibosses.
func _check_bar_boss() -> void:
	if not ResourceLoader.exists("res://scenes/enemies/kernel_corrupt.tscn"):
		return # ya reportado como falta
	_exige(ResourceLoader.exists("res://scenes/hud.tscn"), "falta scenes/hud.tscn")
	var boss: Node2D = load("res://scenes/enemies/kernel_corrupt.tscn").instantiate()
	root.add_child(boss)
	await process_frame
	var grid = load("res://scripts/systems/spatial_grid.gd").new()
	root.add_child(grid)
	var objetivo := Node2D.new()
	objetivo.global_position = Vector2(90.0, 200.0)
	root.add_child(objetivo)
	boss.call("reset", Vector2(90.0, 60.0), {"grid": grid, "player": objetivo})
	var hud = load("res://scenes/hud.tscn").instantiate()
	root.add_child(hud)
	await process_frame
	_exige(hud.has_method("show_boss") and hud.has_method("hide_boss"), \
			"el HUD no has show_boss()/hide_boss()")
	if not (hud.has_method("show_boss") and hud.has_method("hide_boss")):
		for n in [hud, boss, grid, objetivo]:
			n.queue_free()
		await process_frame
		return
	hud.call("show_boss", tr("BOSS_KERNEL_CORRUPT"), boss)
	var bar: ProgressBar = hud.get_node_or_null("%BossBar")
	_exige(bar != null and bar.is_visible_in_tree(), "la bar de boss no se mostró")
	if bar != null:
		_exige(is_equal_approx(bar.value, 100.0), "la bar de boss no arrancó en 100 (%.1f)" % bar.value)
		boss.call("receive_dano", float(boss.get("max_health")) * 0.5)
		_exige(absf(bar.value - 50.0) < 1.0, "la bar de boss no refleja el daño (%.1f)" % bar.value)
	# Elite label for minibosses (normal enemy with elite=true).
	var worm: Node2D = load("res://scenes/worm.tscn").instantiate()
	root.add_child(worm)
	await process_frame
	worm.call("reset", Vector2(50.0, 50.0), {"health": 20.0, "speed": 40.0,
			"dano_contacto": 10.0, "grid": grid, "player": objetivo, "elite": true})
	hud.call("show_boss", tr("ENEMY_WORM"), worm)
	await process_frame
	var etiq: Label = hud.get_node_or_null("%BossLabel")
	_exige(etiq != null and str(etiq.text).contains(tr("ENEMY_ELITE")), \
			"sin rótulo de élite para el miniboss (%s)" % (etiq.text if etiq != null else "sin node"))
	# The boss dies -> boss_dead signal and the bar hides.
	var hidden := [false]
	boss.connect("boss_dead", func(_p: Vector2) -> void:
			hud.call("hide_boss")
			hidden[0] = true)
	boss.call("receive_dano", float(boss.get("max_health")) * 3.0)
	Engine.time_scale = 40.0
	for i in 150:
		await process_frame
		if hidden[0]:
			break
	Engine.time_scale = 1.0
	_exige(hidden[0], "el boss no emitió boss_dead tras morir")
	if bar != null:
		_exige(not bar.is_visible_in_tree(), "la bar de boss quedó visible tras la death")
	for n in [hud, boss, worm, grid, objetivo]:
		n.queue_free()
	await process_frame

# --- Fase 3, T8: events, items, infección y rendimiento (S3/S4/S5/S10) ----

const EVENTOS_T8: Array[String] = ["pantallazo_azul", "lluvia_popups", "sobrecarga"]
const RUTAS_EVENTOS_T8: Array[String] = [
	"res://scripts/events/event_base.gd",
	"res://scripts/events/pantallazo_azul.gd",
	"res://scripts/events/lluvia_popups.gd",
	"res://scripts/events/sobrecarga.gd",
]

func _check_fase3_t8() -> void:
	print("-- T8: events, items, infección y rendimiento (S3/S4/S5/S10) --")
	_check_t8_estaticos()
	await _check_events_t8()
	await _check_items_t8()
	await _check_infection_t8()
	await _check_densidad_t8()
	await _simular_nucleo()

## Does the script of `path` declare the method `metodo`? (without instantiating)
func _script_has_metodo(path: String, metodo: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var s = load(path)
	if s == null:
		return false
	for m in s.get_script_method_list():
		if str(m.get("name")) == metodo:
			return true
	return false

## Statics: scripts, deleted garbage artifact, event tables, sfx,
## sprites and texts of T8.
func _check_t8_estaticos() -> void:
	for r in RUTAS_EVENTOS_T8:
		_exige(FileAccess.file_exists(r), "falta " + r)
	_exige(FileAccess.file_exists("res://scripts/systems/items.gd"), "falta scripts/systems/items.gd")
	# Garbage artifact of T7 (wrong name; no code loads it).
	_exige(not FileAccess.file_exists("res://resources/stages/placa_corrupta.tres"),
			"resources/stages/placa_corrupta.tres no debe existir (artefacto de T7)")
	# Each stage schedules at least one event and only with valid keys.
	for path in ETAPAS_RUTAS:
		if not ResourceLoader.exists(path):
			continue
		var sd = load(path)
		var con_events := false
		for t in sd.get("tramos"):
			var claves_tramo: Array = t.get("events", [])
			for clave in claves_tramo:
				_exige(EVENTOS_T8.has(str(clave)), "%s: clave de event inválida %s" % [path, str(clave)])
			if not claves_tramo.is_empty():
				con_events = true
		_exige(con_events, "%s: ningún tramo programa events" % path)
	# Common API of the events (script level): iniciar(duracion).
	for r in RUTAS_EVENTOS_T8:
		_exige(_script_has_metodo(r, "iniciar"), r + " sin iniciar(duracion)")
	# The pools expose the active enemies (Blue screen freezes them).
	_exige(_script_has_metodo("res://scripts/systems/node_pool.gd", "nodes_in_use"),
			"NodePool sin nodes_in_use()")
	_exige(_script_has_metodo("res://scripts/systems/enemy_pools.gd", "enemies_active"),
			"EnemyPools sin enemies_active()")
	# The player heals (Backup item).
	_exige(_script_has_metodo("res://scripts/player/player.gd", "curar"), "player.gd sin curar(cantidad)")
	# GameState: infection meter with reset per stage.
	_exige(_gs != null and _gs.get("infection") != null, "GameState sin campo infection")
	_exige(_script_has_metodo("res://scripts/autoload/game_state.gd", "add_infection"),
			"GameState sin add_infection(cantidad)")
	_exige(_script_has_metodo("res://scripts/autoload/game_state.gd", "reduce_infection"),
			"GameState sin reduce_infection(cantidad)")
	# main.tscn hosts the items node.
	var main_txt := FileAccess.get_file_as_string("res://scenes/main.tscn")
	_exige(main_txt.contains("Objetos"), "main.tscn sin node Objetos")
	# Sfx placeholder nuevos (T8).
	for n in ["event_notice", "backup", "defrag", "formatear", "infection"]:
		_exige(_hay_audio("sfx", n + "_1"), "falta sfx " + n + "_1")
		_exige(_hay_audio("sfx", n + "_2"), "falta sfx " + n + "_2")
	# Sprites of the items and infection icon.
	for r in ["sprites/item_backup.png", "sprites/item_defrag.png", "sprites/item_formatear.png"]:
		_exige(FileAccess.file_exists("res://assets/" + r), "falta assets/" + r)
	_exige(FileAccess.file_exists("res://assets/sprites/icon_infection.png"), "falta assets/sprites/icon_infection.png")
	# es/en texts (event notices, items and infection).
	var claves := ["EVENTO_PANTALLAZO_AZUL", "EVENTO_LLUVIA_POPUPS", "EVENTO_SOBRECARGA", \
			"OBJETO_BACKUP", "OBJETO_DEFRAG", "OBJETO_FORMATEAR", "HUD_INFECTION"]
	TranslationServer.set_locale("es")
	for c in claves:
		_exige(tr(c) != c and tr(c) != "", "falta traducción es de " + c)
	TranslationServer.set_locale("en")
	for c in claves:
		_exige(tr(c) != c and tr(c) != "", "falta traducción en de " + c)
	TranslationServer.set_locale("es")

## (S3) Common API of the events in isolation: iniciar(fin), active and
## finalizado signal (once only on expiry).
func _check_events_api() -> void:
	for clave in EVENTOS_T8:
		var path := "res://scripts/events/%s.gd" % clave
		if not FileAccess.file_exists(path):
			continue # ya reportado como falta
		var e = load(path).new()
		# Without add to the tree: the countdown is driven by hand so the
		# engine does not mix with the check.
		_exige(e.has_method("iniciar"), "%s sin iniciar(duracion)" % clave)
		_exige(e.has_signal("finalizado"), "%s sin señal finalizado" % clave)
		var fin: Array = []
		e.connect("finalizado", func(c: String) -> void: fin.append(c))
		if e.has_method("configurar"):
			e.call("configurar", null) # sin dependencias: el event no spawnea
		var dur := float(e.get("duracion"))
		_exige(dur > 0.0, "%s sin duracion > 0" % clave)
		e.call("iniciar", dur)
		_exige(bool(e.get("active")), "%s: active == false tras iniciar()" % clave)
		e.call("_process", dur + 0.5)
		_exige(not bool(e.get("active")), "%s: active == true tras expirar" % clave)
		_exige(fin.size() == 1 and str(fin[0]) == clave, \
				"%s: finalizado no se emitió una sola vez (%s)" % [clave, JSON.stringify(fin)])
		e.queue_free()

## (S3) Integration: the spawner fires the events of the active stage's table
## (fixed seed), with notice, reversible effect (Blue screen freezes and
## reduces spawns) and Rain/Overload waves.
func _check_events_t8() -> void:
	print("-- T8: events guionizados (S3) --")
	_check_events_api()
	var spawner_path := "res://scripts/systems/spawner.gd"
	var pools_path := "res://scripts/systems/enemy_pools.gd"
	var path_stage := "res://scripts/systems/stage_data.gd"
	if not (ResourceLoader.exists(spawner_path) and ResourceLoader.exists(pools_path) \
			and ResourceLoader.exists(path_stage)):
		return # ya reportado como falta
	var sd_script = load(path_stage)
	# Test stage: roster only worms (everything else comes from events),
	# kill density and the 3 events scheduled in segment 0.
	var stage = sd_script.new()
	stage.set("name_clave", "STAGE_PLACA_BASE")
	stage.set("path_tileset", "res://assets/tilesets/placa_base.png")
	stage.set("duracion_segundos", 540.0)
	stage.set("tramos", [{
		"minuto_desde": 0,
		"roster": [{"type": "worm", "peso": 10.0, "cantidad_lote": 1, "elite": false}],
		"densidad_min": 6.0,
		"intervalo_spawn": 1.0,
		"events": ["pantallazo_azul", "lluvia_popups", "sobrecarga"],
	}])
	_gs.call("set_state", 0)
	var pools = load(pools_path).new()
	root.add_child(pools)
	var grid = load("res://scripts/systems/spatial_grid.gd").new()
	root.add_child(grid)
	var player := Node2D.new()
	player.global_position = Vector2(90.0, 160.0)
	root.add_child(player)
	var spawner = load(spawner_path).new()
	root.add_child(spawner)
	await process_frame
	if not spawner.has_method("set_stage"):
		for n in [spawner, pools, grid, player]:
			n.queue_free()
		await process_frame
		return
	spawner.call("configurar", pools, grid, player)
	spawner.call("set_stage", stage)
	_gs.call("new_run", 999)
	spawner.call("reseed", 4242)
	var notices: Array = []
	if spawner.has_signal("event_notice"):
		spawner.connect("event_notice", func(c: String) -> void: notices.append(c))
	var finalizados: Array = []
	for clave in EVENTOS_T8:
		var event_node: Node = spawner.get_node_or_null("Eventos/" + clave)
		if event_node != null and event_node.has_signal("finalizado"):
			event_node.connect("finalizado", func(c: String) -> void: finalizados.append(c))
	# Observation of the freezing (Blue screen) and its reversibility.
	var congelado_observado := false
	var modificador_observado := 0.0
	var muestra_congelada: Node2D = null
	var t_verificacion := -1.0
	var reversible_ok := true
	Engine.time_scale = 30.0
	var t0 := Time.get_ticks_msec()
	while float(_gs.get("time")) < 200.0:
		if (Time.get_ticks_msec() - t0) / 1000.0 > 30.0:
			fallos.append("la simulación de events no llegó a 200 s de juego en 30 s reales")
			break
		var pantallazo: Node = spawner.get_node_or_null("Eventos/pantallazo_azul")
		if pantallazo != null and bool(pantallazo.get("active")):
			modificador_observado = maxf(modificador_observado, float(pantallazo.get("modificador_spawn")))
			if not congelado_observado and pools.has_method("enemies_active"):
				for e in pools.call("enemies_active"):
					if float(e.get("_aturdir")) > 0.0:
						congelado_observado = true
						muestra_congelada = e
						break
			if t_verificacion < 0.0:
				# The freezing lasts 2 s: checked 3.5 s after
				# verlo active (ya expirado y reversible).
				t_verificacion = float(_gs.get("time")) + 3.5
		elif t_verificacion > 0.0 and float(_gs.get("time")) >= t_verificacion:
			if muestra_congelada != null and is_instance_valid(muestra_congelada):
				reversible_ok = float(muestra_congelada.get("_aturdir")) <= 0.0
			t_verificacion = -2.0 # ya verificado
		await process_frame
	Engine.time_scale = 1.0
	var types: Dictionary = spawner.call("types_spawnidos")
	for clave in EVENTOS_T8:
		_exige(notices.has(clave), "el event %s no se disparó en 200 s (notices: %s)" % [clave, JSON.stringify(notices)])
		_exige(finalizados.has(clave), "el event %s no finalizó (señal finalizado)" % clave)
	# The stage roster only spawns worms: popup/bug/spam can only
	# come from Popup rain and Overload.
	_exige(int(types.get("popup", 0)) >= 5, \
			"Lluvia de popups no spawnió popups suficientes (%d)" % int(types.get("popup", 0)))
	_exige(int(types.get("spam", 0)) >= 5 and int(types.get("bug", 0)) >= 3, \
			"Overload no spawnió la oleada de Bug/Spam (spam %d, bug %d)" \
			% [int(types.get("spam", 0)), int(types.get("bug", 0))])
	_exige(congelado_observado, "Pantallazo azul no congeló enemies (aturdir > 0 nunca observado)")
	_exige(reversible_ok, "Pantallazo azul: el congelamiento no fue reversible")
	_exige(modificador_observado > 1.0, "Pantallazo azul no redujo el spawn mientras estaba active")
	var pantallazo_fin: Node = spawner.get_node_or_null("Eventos/pantallazo_azul")
	if pantallazo_fin != null:
		_exige(is_equal_approx(float(pantallazo_fin.get("modificador_spawn")), 1.0), \
				"Pantallazo azul: modificador_spawn no volvió a 1.0 (%.2f)" % float(pantallazo_fin.get("modificador_spawn")))
	for n in [spawner, pools, grid, player]:
		n.queue_free()
	await process_frame

## (S4) Ground objects: they appear by time, are picked by touching and
## apply their effect (heal 30 %, area damage, damage+stun in radius).
func _check_items_t8() -> void:
	print("-- T8: items en el suelo (S4) --")
	var path := "res://scripts/systems/items.gd"
	if not FileAccess.file_exists(path) or not ResourceLoader.exists("res://scenes/player.tscn"):
		return # ya reportado como falta
	_gs.call("set_state", 0)
	_gs.call("new_run", 777) # JUGANDO: Items y player procesan
	var has_infection := _gs.get("infection") != null
	var player: Node2D = load("res://scenes/player.tscn").instantiate()
	player.set("invulnerable", true)
	root.add_child(player)
	await process_frame
	var grid = load("res://scripts/systems/spatial_grid.gd").new()
	root.add_child(grid)
	var objs = load(path).new()
	if not objs.has_method("configurar") or not objs.has_method("spawn_item"):
		fallos.append("Objetos sin configurar(player, grid)/spawn_item(type, pos)")
		objs.queue_free()
		player.queue_free()
		grid.queue_free()
		await process_frame
		return
	objs.call("configurar", player, grid)
	root.add_child(objs)
	await process_frame
	# (a) Backup: heals 30 % of max health and kills the infection.
	player.set("health", 40.0)
	if has_infection:
		_gs.set("infection", 50.0)
	objs.call("spawn_item", "backup", player.global_position)
	await process_frame
	await process_frame
	_exige(absf(float(player.get("health")) - 70.0) < 0.5, \
			"Backup no curó al 30 %% (health %.1f, esperada 70)" % float(player.get("health")))
	if has_infection:
		_exige(absf(float(_gs.get("infection")) - 30.0) < 0.5, \
				"Backup no bajó la infección a 30 (%.1f)" % float(_gs.get("infection")))
	# (b) Formatear: area damage around the player (radius 55).
	var enemy := _spawn_enemy_prueba(grid, player, player.global_position + Vector2(40.0, 0.0))
	objs.call("spawn_item", "formatear", player.global_position)
	await process_frame
	await process_frame
	_exige(enemy != null and is_instance_valid(enemy) and float(enemy.get("health")) < 70.0, \
			"Formatear no dañó al enemy cercano (health %.1f)" % (float(enemy.get("health")) if enemy != null and is_instance_valid(enemy) else -1.0))
	# (c) Defrag: damage+stun in large radius (90) and kills the infection.
	if has_infection:
		_gs.set("infection", 50.0)
	var enemy2 := _spawn_enemy_prueba(grid, player, player.global_position + Vector2(0.0, 70.0))
	objs.call("spawn_item", "defrag", player.global_position)
	await process_frame
	await process_frame
	if enemy2 != null and is_instance_valid(enemy2):
		_exige(float(enemy2.get("health")) < 85.0, "Defrag no dañó al enemy en radius 90 (health %.1f)" % float(enemy2.get("health")))
		_exige(float(enemy2.get("_aturdir")) > 0.0, "Defrag no aturdío al enemy")
	else:
		fallos.append("Defrag: el enemy de prueba no existe")
	if has_infection:
		_exige(absf(float(_gs.get("infection")) - 40.0) < 0.5, \
				"Defrag no bajó la infección a 40 (%.1f)" % float(_gs.get("infection")))
	# (d) Spawn by time: near the 60-90 s threshold an item appears.
	if objs.has_method("active"):
		objs.set("_acumulador", 90.0) # el umbral 60-90 s se alcanza en el próximo frame
		objs.set("_proximo", 90.0)
		var aparecido := false
		for i in 10:
			await process_frame
			if not (objs.call("active") as Array).is_empty():
				aparecido = true
				break
		_exige(aparecido, "los items no aparecen con el temporizador (60-90 s)")
	else:
		fallos.append("Objetos sin active() para la comprobación de spawn por time")
	for n in [objs, player, grid]:
		n.queue_free()
	await process_frame

## Test enemy for items: Worm with speed 0 (does not move).
func _spawn_enemy_prueba(grid: Node, player: Node2D, pos: Vector2) -> Node2D:
	if not ResourceLoader.exists("res://scenes/worm.tscn"):
		return null
	var e: Node2D = load("res://scenes/worm.tscn").instantiate()
	root.add_child(e)
	e.call("reset", pos, {"health": 100.0, "speed": 0.0, "dano_contacto": 0.0,
			"grid": grid, "player": player})
	return e

## (S5) Infection level: rises with time, penalizes spawn and XP, rises with
## elite deaths, resets per stage and is seen in the HUD.
func _check_infection_t8() -> void:
	print("-- T8: Nivel de infección (S5) --")
	if _gs == null:
		return
	if _gs.get("infection") == null or not (_gs.has_method("add_infection") and _gs.has_method("reduce_infection")):
		return # ya reportado como falta por las comprobaciones estáticas
	# (a) Reset per stage and rise with stage time.
	_gs.call("new_run", 1)
	_exige(is_equal_approx(float(_gs.get("infection")), 0.0), "la infección no arrancó en 0")
	var antes := float(_gs.get("infection"))
	_gs.call("_process", 10.0) # 10 s de stage sin frames intermedios
	var despues := float(_gs.get("infection"))
	_exige(despues > antes, "la infección no sube con el time de stage (%.3f -> %.3f)" % [antes, despues])
	# (b) Add/reduce clamped to 0..100.
	_gs.call("new_run", 1)
	_gs.call("add_infection", 200.0)
	_exige(is_equal_approx(float(_gs.get("infection")), 100.0), "add_infection no topa en 100")
	_gs.call("reduce_infection", 500.0)
	_exige(is_equal_approx(float(_gs.get("infection")), 0.0), "reduce_infection no toca suelo en 0")
	# (c) The chosen proportional penalty is on spawn rate (up to
	# +50 % at infection 100; see game_state.gd): checked with the same
	# seed in (d). There is no XP penalty (the chosen rule is
	# documented in FASES.md/README).
	# (d) Spawn penalty: same seed, infection 100 spawns more.
	await _check_penalizacion_spawn_infection()
	# (e) An elite death raises the infection.
	await _check_infection_elite()
	# (f) HUD: bar with icon reflecting the meter and event notice.
	await _check_hud_infection()

## (S5/d) Same seed and stage: with infection 100 the spawner produces more
## kills spawns in 30 s than with infection 0 (interval reduced up to -33 %).
func _check_penalizacion_spawn_infection() -> void:
	if _gs.get("infection") == null:
		return # ya reportado como falta
	var spawner_path := "res://scripts/systems/spawner.gd"
	var pools_path := "res://scripts/systems/enemy_pools.gd"
	var path_stage := "res://scripts/systems/stage_data.gd"
	if not (ResourceLoader.exists(spawner_path) and ResourceLoader.exists(pools_path) \
			and ResourceLoader.exists(path_stage)):
		return
	var sd_script = load(path_stage)
	var stage = sd_script.new()
	stage.set("name_clave", "STAGE_PLACA_BASE")
	stage.set("path_tileset", "res://assets/tilesets/placa_base.png")
	stage.set("duracion_segundos", 540.0)
	stage.set("tramos", [{
		"minuto_desde": 0,
		"roster": [{"type": "worm", "peso": 10.0, "cantidad_lote": 1, "elite": false}],
		"densidad_min": 0.0,
		"intervalo_spawn": 1.0,
		"events": [],
	}])
	var pools = load(pools_path).new()
	root.add_child(pools)
	var grid = load("res://scripts/systems/spatial_grid.gd").new()
	root.add_child(grid)
	var player := Node2D.new()
	player.global_position = Vector2(90.0, 160.0)
	root.add_child(player)
	var spawner = load(spawner_path).new()
	root.add_child(spawner)
	await process_frame
	spawner.call("configurar", pools, grid, player)
	var delta := 1.0 / 30.0
	# Ventana A: infección 0.
	_gs.call("new_run", 555)
	spawner.call("set_stage", stage)
	spawner.call("reseed", 31337)
	_gs.set("infection", 0.0)
	var base_a := int(spawner.call("types_spawnidos").get("worm", 0))
	for i in range(int(30.0 / delta)):
		_gs.set("time", float(i) * delta)
		spawner.call("_process", delta)
	var spawns_a := int(spawner.call("types_spawnidos").get("worm", 0)) - base_a
	# Ventana B: infección 100, misma seed.
	_gs.call("new_run", 555)
	spawner.call("set_stage", stage)
	spawner.call("reseed", 31337)
	_gs.set("infection", 100.0)
	var base_b := int(spawner.call("types_spawnidos").get("worm", 0))
	for i in range(int(30.0 / delta)):
		_gs.set("time", float(i) * delta)
		spawner.call("_process", delta)
	_gs.set("infection", 0.0)
	var spawns_b := int(spawner.call("types_spawnidos").get("worm", 0)) - base_b
	_exige(spawns_a > 0, "sin infección el spawner no spawnéó nada en 30 s (%d)" % spawns_a)
	_exige(spawns_b > spawns_a, "la infección no aumentó el spawn (inf 0: %d, inf 100: %d)" % [spawns_a, spawns_b])
	for n in [spawner, pools, grid, player]:
		n.queue_free()
	await process_frame

## (S5/e) Killing an elite raises the infection (the corruption is released on death).
func _check_infection_elite() -> void:
	if _gs.get("infection") == null:
		return # ya reportado como falta
	var spawner_path := "res://scripts/systems/spawner.gd"
	var pools_path := "res://scripts/systems/enemy_pools.gd"
	var path_stage := "res://scripts/systems/stage_data.gd"
	if not (ResourceLoader.exists(spawner_path) and ResourceLoader.exists(pools_path) \
			and ResourceLoader.exists(path_stage)):
		return
	var sd_script = load(path_stage)
	var stage = sd_script.new()
	stage.set("name_clave", "STAGE_PLACA_BASE")
	stage.set("path_tileset", "res://assets/tilesets/placa_base.png")
	stage.set("duracion_segundos", 540.0)
	stage.set("tramos", [{
		"minuto_desde": 0,
		"roster": [{"type": "worm", "peso": 10.0, "cantidad_lote": 1, "elite": false}],
		"densidad_min": 0.0,
		"intervalo_spawn": 1.0,
		"events": [],
	}])
	var pools = load(pools_path).new()
	root.add_child(pools)
	var grid = load("res://scripts/systems/spatial_grid.gd").new()
	root.add_child(grid)
	var player := Node2D.new()
	player.global_position = Vector2(90.0, 160.0)
	root.add_child(player)
	var spawner = load(spawner_path).new()
	root.add_child(spawner)
	await process_frame
	spawner.call("configurar", pools, grid, player)
	spawner.call("set_stage", stage)
	_gs.call("new_run", 42)
	var capturado: Array = []
	spawner.connect("miniboss_spawn", func(n: Node) -> void: capturado.append(n))
	spawner.call("spawn_miniboss", "ransomware", 1)
	_exige(not capturado.is_empty(), "no se spawnéó el élite de prueba")
	if not capturado.is_empty():
		_gs.set("infection", 0.0)
		capturado[0].call("receive_dano", 999999.0) # death sincrónica
		_exige(is_equal_approx(float(_gs.get("infection")), 5.0), \
				"morir un élite no subió la infección a 5 (%.2f)" % float(_gs.get("infection")))
	_gs.set("infection", 0.0)
	for n in [spawner, pools, grid, player]:
		n.queue_free()
	await process_frame

## (S5/f) The HUD shows the infection (own bar with icon) and the event
## notice as accessible subtitle; the meter resets per stage.
func _check_hud_infection() -> void:
	if not ResourceLoader.exists("res://scenes/hud.tscn"):
		return # ya reportado como falta
	if _gs.get("infection") == null:
		return # ya reportado como falta
	_gs.call("new_run", 9)
	_gs.set("infection", 42.0)
	var hud = load("res://scenes/hud.tscn").instantiate()
	root.add_child(hud)
	await process_frame
	await process_frame
	var bar: Control = hud.get_node_or_null("%InfectionBar")
	_exige(bar != null, "el HUD no has %InfectionBar")
	if bar == null:
		hud.queue_free()
		await process_frame
		return
	# UI Kit v2 (T2, S5): segmented bar; 42 % with 5 segments = 2 full.
	_exige(int(bar.get("segmentos_llenos")) == 2, \
			"la bar de infección no refleja GameState.infection (%d segmentos)" \
			% int(bar.get("segmentos_llenos")))
	var icono: TextureRect = hud.get_node_or_null("%InfectionIcon")
	_exige(icono != null and icono.texture != null, "la bar de infección no has icono")
	# Event notice (accessible subtitle reuses the HUD Notice label).
	if hud.has_method("show_event_notice"):
		hud.call("show_event_notice", "pantallazo_azul")
		await process_frame
		var notice: Label = hud.get_node_or_null("%Notice")
		_exige(notice != null and notice.visible and str(notice.text) == tr("EVENTO_PANTALLAZO_AZUL"), \
				"el notice de event no se mostró (%s)" % (str(notice.text) if notice != null else "sin node"))
	# Reset per stage.
	_gs.call("new_run", 9)
	_exige(is_equal_approx(float(_gs.get("infection")), 0.0), "la infección no se resetea al empezar stage")
	await process_frame
	_exige(int(bar.get("segmentos_llenos")) == 0, "la bar de infección no se reseteó (%d segmentos)" \
			% int(bar.get("segmentos_llenos")))
	hud.queue_free()
	await process_frame

## (S10) Headless performance: with the 6 types + boss the population reaches
## 300+ active, the per-type sub-pools do not grow and the observed FPS is
## measured. Density is forced with a test StageData (densidad_min 300).
func _check_densidad_t8() -> void:
	print("-- T8: rendimiento con densidad 300+ (S10) --")
	var spawner_path := "res://scripts/systems/spawner.gd"
	var pools_path := "res://scripts/systems/enemy_pools.gd"
	var path_stage := "res://scripts/systems/stage_data.gd"
	if not (ResourceLoader.exists(spawner_path) and ResourceLoader.exists(pools_path) \
			and ResourceLoader.exists(path_stage)):
		return
	var sd_script = load(path_stage)
	var stage = sd_script.new()
	stage.set("name_clave", "STAGE_PLACA_BASE")
	stage.set("path_tileset", "res://assets/tilesets/placa_base.png")
	stage.set("duracion_segundos", 540.0)
	stage.set("tramos", [{
		"minuto_desde": 0,
		"roster": [
			{"type": "worm", "peso": 8.0, "cantidad_lote": 2, "elite": false},
			{"type": "trojan", "peso": 2.0, "cantidad_lote": 1, "elite": false},
			{"type": "popup", "peso": 3.0, "cantidad_lote": 1, "elite": false},
			{"type": "spam", "peso": 5.0, "cantidad_lote": 3, "elite": false},
			{"type": "bug", "peso": 3.0, "cantidad_lote": 1, "elite": false},
			{"type": "ransomware", "peso": 1.0, "cantidad_lote": 1, "elite": true},
		],
		"densidad_min": 300.0,
		"intervalo_spawn": 0.5,
		"events": [],
	}])
	stage.set("boss", {"escena": "res://scenes/enemies/kernel_corrupt.tscn", "minuto": 2.0})
	_gs.call("set_state", 0)
	var pools = load(pools_path).new()
	root.add_child(pools)
	await process_frame
	# Totals of each sub-pool at start: they must not grow during the test.
	var totales_antes := {}
	for type in pools.call("types"):
		var sub: Node = pools.get_node_or_null("Pool_" + str(type))
		totales_antes[str(type)] = int(sub.get("total")) if sub != null else -1
	var grid = load("res://scripts/systems/spatial_grid.gd").new()
	root.add_child(grid)
	var player := Node2D.new()
	player.global_position = Vector2(90.0, 160.0)
	player.add_to_group("player")
	root.add_child(player)
	var spawner = load(spawner_path).new()
	root.add_child(spawner)
	await process_frame
	spawner.call("configurar", pools, grid, player)
	spawner.call("set_stage", stage)
	_gs.call("new_run", 2024)
	spawner.call("reseed", 99)
	var bosses: Array = []
	if spawner.has_signal("boss_spawn"):
		spawner.connect("boss_spawn", func(n: Node) -> void: bosses.append(n))
	Engine.time_scale = 30.0
	var t0 := Time.get_ticks_msec()
	var max_active := 0
	var fps_frames := 0
	var fps_t0 := -1
	var pools_grew := false
	while (Time.get_ticks_msec() - t0) / 1000.0 < 25.0:
		var active: int = int(pools.get("active"))
		max_active = maxi(max_active, active)
		if active >= 300:
			if fps_t0 < 0:
				fps_t0 = Time.get_ticks_msec()
			fps_frames += 1
		if not pools_grew:
			for type in totales_antes:
				var sub: Node = pools.get_node_or_null("Pool_" + str(type))
				if sub != null and int(sub.get("total")) != int(totales_antes[type]):
					pools_grew = true
		if max_active >= 300 and not bosses.is_empty() and fps_frames > 90:
			break # objetivo cumplido: salir antes
		await process_frame
	Engine.time_scale = 1.0
	var fps := 0.0
	if fps_frames > 1 and fps_t0 > 0:
		fps = fps_frames * 1000.0 / float(Time.get_ticks_msec() - fps_t0)
	print("   FPS headless con >= 300 enemies: %.1f (población máx %d, boss spawnido: %s)" \
			% [fps, max_active, not bosses.is_empty()])
	_exige(max_active >= 300, "la población no llegó a 300 activas (máx %d)" % max_active)
	_exige(not bosses.is_empty(), "el boss no apareció durante la densidad 300")
	var types: Dictionary = spawner.call("types_spawnidos")
	for e in TODOS_ENEMIGOS_FASE3:
		_exige(int(types.get(e, 0)) > 0, "el type %s no apareció en la densidad 300" % e)
	_exige(not pools_grew, "algún sub-pool creció con densidad 300")
	_exige(int(pools.get("total")) == 320, "el total de pools cambió (%d != 320)" % int(pools.get("total")))
	for j in bosses:
		if is_instance_valid(j):
			j.queue_free()
	for n in [spawner, pools, grid, player]:
		n.queue_free()
	await process_frame

## (S10) Full stage simulation with boss: core (Corrupt Kernel at
## minute 7) to the end (victory by boss dead or scan 100 %).
func _simular_nucleo() -> void:
	print("-- T8: simulación de stage completa con boss (núcleo) --")
	if not ResourceLoader.exists("res://scenes/main.tscn"):
		return
	_gs.call("set_state", 0)
	var main = load("res://scenes/main.tscn").instantiate()
	main.set("run_seed", SEMILLA_FIJA)
	main.set("skip_menu", true)
	_gs.set("stage_solicitada", 4) # núcleo: main lo lee al arrancar
	root.add_child(main)
	await process_frame
	await process_frame
	var player: Node = main.get_node_or_null("Jugador")
	var pool: Node = main.get_node_or_null("Enemigos/Pool")
	if player == null or pool == null:
		fallos.append("núcleo: main.tscn sin Jugador o sin Enemigos/Pool")
		main.queue_free()
		_gs.set("stage_solicitada", -1)
		await process_frame
		return
	player.set("invulnerable", true)
	var spawner: Node = main.get_node_or_null("Spawner")
	var bosses: Array = []
	if spawner != null and spawner.has_signal("boss_spawn"):
		spawner.connect("boss_spawn", func(n: Node) -> void: bosses.append(n))
	var panel = main.get_node_or_null("PanelNivel")
	Engine.time_scale = TIME_SCALE_PRUEBA
	var t0 := Time.get_ticks_msec()
	var max_active := 0
	while float(_gs.call("progress_scan")) < 1.0 and not bool(_gs.call("ha_terminado")):
		if (Time.get_ticks_msec() - t0) / 1000.0 > LIMITE_PARED_S:
			fallos.append("la simulación de núcleo no terminó en %.0f s reales (scan %.1f %%)" \
					% [LIMITE_PARED_S, float(_gs.call("progress_scan")) * 100.0])
			break
		max_active = maxi(max_active, int(pool.get("active")))
		if panel != null and bool(panel.call("is_open")):
			panel.call("aceptar_primera_para_prueba")
		await process_frame
	Engine.time_scale = 1.0
	_exige(not bosses.is_empty(), "núcleo: el boss Kernel Corrupto no apareció en la run")
	_exige(bool(_gs.call("ha_terminado")), "núcleo: la run no terminó en FIN")
	_exige(int(_gs.get("kills")) > 0, "núcleo: el contador de kills no subió")
	_exige(max_active <= int(pool.get("total")), \
			"núcleo: más enemies active (%d) que el pool (%d)" % [max_active, int(pool.get("total"))])
	print("   time de juego: %.0f s | kills: %d | level: %d | población máx: %d / pool %d | boss spawnido: %s" \
			% [float(_gs.get("time")), int(_gs.get("kills")), int(_gs.get("level")), \
				max_active, int(pool.get("total")), not bosses.is_empty()])
	main.queue_free()
	_gs.set("stage_solicitada", -1) # no interferir con otras simulaciones
	await process_frame

# --- Web touch bugfix (T9, S1-S3): joystick group + browser input --------------

## (S1/S2) The Joystick node of main.tscn belongs to the "touch_joystick"
## group (player.gd looks it up by that group) and, with Platform.has_touch()
## active and GameState.jugando(), an InputEventScreenTouch/ScreenDrag produces
## analog direction in the joystick and player movement in the expected
## direction. (S3) The jugando() gate keeps the joystick inert in PAUSA (level
## panel) and Platform.has_touch() does not blow up in headless.
func _check_tienda() -> void:
	print("-- Fase 4 T16: Panel de Control (tienda persistente) --")
	var sm: Node = root.get_node_or_null("SaveManager")
	_exige(sm != null and sm.has_method("buy_upgrade"), "SaveManager sin buy_upgrade")
	if sm == null:
		return
	var up: ShopUpgrade = load("res://resources/shop/vida.tres")
	_exige(up != null and up.id == "vida" and up.max_niveles == 5, "shop/vida.tres inválido")
	sm.call("add_crypto_bits", 1000)
	var bits0: int = int(sm.call("get_crypto_bits"))
	_exige(bool(sm.call("buy_upgrade", up)), "compra con fondos falló")
	_exige(int(sm.call("get_shop_level", "vida")) == 1, "nivel de shop no subió a 1")
	_exige(int(sm.call("get_crypto_bits")) == bits0 - up.costo_para(0), "cripto-bits no descontados")
	# max_niveles cap
	sm.call("add_crypto_bits", 100000)
	var guard := 0
	while int(sm.call("get_shop_level", "vida")) < up.max_niveles and guard < 10:
		bool(sm.call("buy_upgrade", up))
		guard += 1
	_exige(int(sm.call("get_shop_level", "vida")) == up.max_niveles, "no se alcanzó max_niveles")
	_exige(not bool(sm.call("buy_upgrade", up)), "compra sobre el tope debió fallar")
	# without funds
	var sm2: Node = sm
	sm2.call("add_crypto_bits", -1000000)
	_exige(not bool(sm2.call("buy_upgrade", load("res://resources/shop/dano.tres"))), "compra sin fondos debió fallar")
	# persistence: the saved JSON carries shop_levels
	var f := FileAccess.open("user://save.json", FileAccess.READ)
	_exige(f != null, "save.json ausente tras comprar")
	if f:
		var parsed = JSON.parse_string(f.get_as_text())
		_exige(parsed is Dictionary and parsed.has("shop_levels") 				and int((parsed as Dictionary)["shop_levels"].get("vida", 0)) == up.max_niveles, \
				"shop_levels no persistido en save.json")
	# application at run start: player with bought health
	sm2.call("add_crypto_bits", 0)
	sm2.set("data", (sm2.get("data") as Dictionary).duplicate(true))
	(sm2.get("data") as Dictionary)["shop_levels"] = {"vida": 2}
	sm2.call("save_data")
	var player = load("res://scenes/player.tscn").instantiate()
	root.add_child(player)
	await process_frame
	_exige(is_equal_approx(float(player.get("max_health")), 120.0), \
			"player no aplicó vida de tienda (max_health=%s)" % str(player.get("max_health")))
	player.queue_free()
	await process_frame
	# restore test state
	(sm2.get("data") as Dictionary)["shop_levels"] = {}
	(sm2.get("data") as Dictionary)["crypto_bits"] = 0
	sm2.call("save_data")

func _check_personajes() -> void:
	print("-- Fase 4 T17: personajes (selección + stats + persistencia) --")
	var sm: Node = root.get_node_or_null("SaveManager")
	if sm == null:
		fallos.append("personajes: SaveManager ausente")
		return
	_exige(str(sm.call("get_character")) == "sentinel" or str(sm.call("get_character")) != "",
			"personajes: get_character inválido")
	_exige(bool(sm.call("is_character_unlocked", "sentinel")), "sentinel debe estar desbloqueado")
	_exige(not bool(sm.call("is_character_unlocked", "honeypot")), "honeypot no debería estar desbloqueado")
	sm.call("add_crypto_bits", 400)
	_exige(bool(sm.call("buy_character", 300)), "compra de personaje sin fondos falló")
	sm.call("unlock_character", "honeypot")
	sm.call("set_character", "honeypot")
	_exige(str(sm.call("get_character")) == "honeypot", "selección no persistió en memoria")
	var f := FileAccess.open("user://save.json", FileAccess.READ)
	if f:
		var parsed = JSON.parse_string(f.get_as_text())
		_exige(parsed is Dictionary and str((parsed as Dictionary).get("character", "")) == "honeypot" \
				and ((parsed as Dictionary).get("characters_unlocked", []) as Array).has("honeypot"), \
				"personaje no persistido en save.json")
	# stats applied at start: honeypot vida_mult 1.3 -> 130
	var player = load("res://scenes/player.tscn").instantiate()
	root.add_child(player)
	await process_frame
	_exige(is_equal_approx(float(player.get("max_health")), 130.0), \
			"player no aplicó vida del personaje (max_health=%s)" % str(player.get("max_health")))
	player.queue_free()
	await process_frame
	# restaurar
	(sm.get("data") as Dictionary)["character"] = "sentinel"
	(sm.get("data") as Dictionary)["characters_unlocked"] = ["sentinel"]
	(sm.get("data") as Dictionary)["crypto_bits"] = 0
	sm.call("save_data")

func _check_logros() -> void:
	print("-- Fase 4 T18: logros (evaluación + persistencia + migración) --")
	var sm: Node = root.get_node_or_null("SaveManager")
	if sm == null:
		fallos.append("logros: SaveManager ausente")
		return
	_exige(sm.has_method("evaluar_logros"), "SaveManager sin evaluar_logros")
	var nuevos: Array = sm.call("evaluar_logros", {
			"kills": 600, "time": 400.0, "victoria": true, "stage": 4,
			"crypto_run": 600, "no_damage": true})
	_exige(nuevos.size() >= 6, "evaluación con run perfecta devolvió %d logros (esperaba >=6)" % nuevos.size())
	_exige(bool(sm.call("is_achievement_unlocked", "boss_slayer")), "boss_slayer no se desbloqueó")
	_exige(bool(sm.call("is_achievement_unlocked", "clean_run")), "clean_run no se desbloqueó")
	# idempotencia: segunda evaluación no devuelve nuevos
	var otros: Array = sm.call("evaluar_logros", {
			"kills": 600, "time": 400.0, "victoria": true, "stage": 4,
			"crypto_run": 600, "no_damage": true})
	_exige(otros.is_empty(), "re-evaluación devolvió logros ya desbloqueados: %s" % str(otros))
	# persistence in save.json
	var f := FileAccess.open("user://save.json", FileAccess.READ)
	if f:
		var parsed = JSON.parse_string(f.get_as_text())
		_exige(parsed is Dictionary and (parsed as Dictionary).has("achievements") \
				and ((parsed as Dictionary)["achievements"] as Array).has("boss_slayer"), \
				"logros no persistidos en save.json")
	# mini-evaluador: condiciones falsas no filtran
	_exige(Achievements.evaluados({"kills": 0, "time": 0.0, "victoria": false, \
			"stage": 0, "crypto_run": 0, "no_damage": false}).is_empty(), \
			"evaluador con contexto vacío devolvió logros")
	# restore test state
	(sm.get("data") as Dictionary)["achievements"] = []
	sm.call("save_data")

func _check_tactil_web() -> void:
	print("-- Bugfix táctil web (T9, S1-S3): grupo + entrada del joystick --")
	# (0) Platform.has_touch() does not blow up in headless and returns bool.
	var plat: Node = root.get_node_or_null("Platform")
	_exige(plat != null, "autoload Platform no accesible")
	if plat != null:
		var ht = plat.call("has_touch")
		_exige(typeof(ht) == TYPE_BOOL, "Platform.has_touch() no devuelve bool")
		# Simulate a browser with touchscreen: force the cached
		# detection (headless has no JavaScriptBridge nor touchscreen).
		if "_touch_cache" in plat:
			plat.set("_touch_cache", true)
			plat.set("_cache_listo", true)
	# Real match with the Joystick node of main.tscn.
	var main = load("res://scenes/main.tscn").instantiate()
	main.set("run_seed", SEMILLA_FIJA)
	main.set("skip_menu", true)
	root.add_child(main)
	await process_frame
	await process_frame
	var joystick: Node = main.get_node_or_null("Joystick")
	var player: Node = main.get_node_or_null("Jugador")
	_exige(joystick != null, "main.tscn sin node Joystick")
	_exige(player != null, "main.tscn sin node Jugador")
	if joystick == null or player == null:
		main.queue_free()
		_gs.call("set_state", 0)
		await process_frame
		return
	# (a) The node belongs to the group player.gd:92 looks up.
	_exige(joystick.is_in_group("touch_joystick"), \
			"el node Joystick no pertenece al grupo touch_joystick (player.gd no recibe la dirección)")
	player.set("invulnerable", true)
	# (b) Touch + drag up with the run in course.
	_gs.call("new_run", SEMILLA_FIJA)
	await process_frame
	var pos_antes: Vector2 = player.global_position
	var toque := InputEventScreenTouch.new()
	toque.index = 0
	toque.pressed = true
	toque.position = Vector2(90.0, 160.0)
	Input.parse_input_event(toque)
	var arrastre := InputEventScreenDrag.new()
	arrastre.index = 0
	# 150 px up: the delta saturates to the stick radius whatever
	# the event scale (window 540x960 -> viewport 180x320).
	arrastre.position = Vector2(90.0, 10.0)
	Input.parse_input_event(arrastre)
	await process_frame
	var dir_js: Vector2 = joystick.get("direccion")
	_exige(dir_js.length() > 0.5, "el joystick no registró la dirección del arrastre (%s)" % dir_js)
	_exige(dir_js.y < -0.5, "la dirección del joystick no es to arriba (%s)" % dir_js)
	# The player ends moving in the expected direction (touch up).
	for i in 30:
		await process_frame
	_exige(player.global_position.y < pos_antes.y - 10.0, \
			"el player no se movió to arriba con el joystick (y %.1f -> %.1f)" % [pos_antes.y, player.global_position.y])
	# Releasing the touch resets the direction.
	var suelta := InputEventScreenTouch.new()
	suelta.index = 0
	suelta.pressed = false
	suelta.position = Vector2(90.0, 130.0)
	Input.parse_input_event(suelta)
	await process_frame
	_exige(joystick.get("direccion") == Vector2.ZERO, \
			"soltar el toque no reseteó la dirección del joystick (%s)" % joystick.get("direccion"))
	# (c) jugando() gate: in PAUSA (level panel open) the joystick is
	# inert even receiving the touch directly.
	_gs.call("set_state", 2) # PAUSA
	var toque_pausa := InputEventScreenTouch.new()
	toque_pausa.index = 0
	toque_pausa.pressed = true
	toque_pausa.position = Vector2(90.0, 160.0)
	joystick.call("_input", toque_pausa)
	_exige(joystick.get("direccion") == Vector2.ZERO, \
			"el joystick procesó un toque con la run en PAUSA (gate jugando() roto)")
	# Limfooterza.
	_gs.call("set_state", 0)
	main.queue_free()
	await process_frame

# --- Offset joystick bugfix on mobile web (T12): event positions
# --- (window space) must be converted to the canvas space where the
# --- _draw(). Con stretch canvas_items + escala entera + centrado, ventana ≠
# --- viewport draws and without the conversion the floating joystick base
# --- appears offset from the touched finger (error grows with distance to origin).

## (a) Unit test of the math with synthetic transforms: the headless scale
## is 1 (identity), so the offset is not reproducible
## headless directly; the synthetic transform (scale 3, with and without
## offset) exercises the window -> canvas conversion the fix applies.
## (b) Integration (touch path, via real _input with parse_input_event): the
## origin and the stick must be the position DELIVERED by the pipeline
## passed through the live viewport transform (ct_inv). Harness: in headless
## the Input queue pre-converts injected positions by the integer
## window/viewport scale (540x960 -> /3) before delivering them to _input, and the
## canvas ct can change between frames (observed headless artifact:
## offset and ~0.32 px, non-deterministic); therefore an listener captures, per
## event, the delivered position TOGETHER with the ct of that instant, and the
## expectation is computed with them (the listener's _input and the joystick's
## run synchronously in the same frame, with the same ct). With the live canvas
## scale = 1 this part is a regression guard of the wiring; the
## discrimination of the conversion is carried by the unit test (a) and the
## code inspection (d).
## (c) Integration (mouse-web path): same with direct _input_ratón (the
## direct call does not pass through the pipeline: the delivered position is the
## delivered), with the ct re-read at the start of the synchronous region;
## Platform.is_web() is not falseable in headless.
## (d) Code inspection: the three paths (touch down, drag and mouse
## web) must go through the _pos_en_canvas helper.
func _check_joystick_canvas() -> void:
	print("-- Joystick en espacio canvas: conversión ventana -> dibujo (T12) --")
	var path_script := "res://scripts/systems/touch_joystick.gd"
	_exige(FileAccess.file_exists(path_script), "falta " + path_script)
	if not FileAccess.file_exists(path_script):
		return
	var s = load(path_script)
	_exige(s != null, "no se pudo cargar touch_joystick.gd")
	if s == null:
		return
	# (a) Synthetic math of the static helper (see unit below). The guard
	# avoids a bare-call error (kills the coroutine and gives a false CHECK
	# OK); has_method covers static methods (checked in 4.8).
	if s.has_method("ventana_a_canvas"):
		_check_ventana_a_canvas_unitario(s)
	else:
		_exige(false, \
				"T12a: touch_joystick.gd sin ventana_a_canvas(pos, transform) (helper estático testeable)")
	# (d) Code inspection: each path must convert its position with the
	# helper (in headless the canvas scale is 1 and there is no other way to
	# demand the wiring of the three paths).
	var fuente := FileAccess.get_file_as_string(path_script)
	for trecho in ["_pos_en_canvas(toque.position)", "_pos_en_canvas(arrastre.position)", \
			"_pos_en_canvas(button.position)", "_pos_en_canvas(m.position)"]:
		_exige(fuente.contains(str(trecho)), \
				"T12d: touch_joystick.gd sin %s (las tres paths deben pasar por el helper _pos_en_canvas)" % str(trecho))
	# (b) Touch integration via the real path (_input via parse_input_event).
	var plat: Node = root.get_node_or_null("Platform")
	if plat != null and "_touch_cache" in plat:
		plat.set("_touch_cache", true)
		plat.set("_cache_listo", true)
	var main = load("res://scenes/main.tscn").instantiate()
	main.set("run_seed", SEMILLA_FIJA)
	main.set("skip_menu", true)
	root.add_child(main)
	await process_frame
	await process_frame
	var joystick: Node = main.get_node_or_null("Joystick")
	if joystick == null:
		fallos.append("T12: main.tscn sin node Joystick")
		main.queue_free()
		_gs.call("set_state", 0)
		await process_frame
		return
	_gs.call("new_run", SEMILLA_FIJA)
	await process_frame
	var vp: Viewport = joystick.get_viewport()
	var ct: Transform2D = vp.get_canvas_transform()
	var radius: float = float(joystick.get("_radius"))
	print("   transform canvas vivo: %s (escala %.2f)" % [ct, ct.get_scale().x])
	# Listener of delivered positions: the headless pipeline pre-converts the
	# injected positions (integer window/viewport scale) before _input,
	# and the canvas ct can change between frames (non-deterministic headless
	# artifact): position + ct per event are captured.
	var oyente := Node.new()
	var oyente_script := GDScript.new()
	oyente_script.source_code = "extends Node\nvar capturas: Array = []\nfunc _input(event: InputEvent) -> void:\n\tif event is InputEventScreenTouch:\n\t\tcapturas.append([(event as InputEventScreenTouch).position, get_viewport().get_canvas_transform()])\n\telif event is InputEventScreenDrag:\n\t\tcapturas.append([(event as InputEventScreenDrag).position, get_viewport().get_canvas_transform()])\n"
	oyente_script.reload()
	oyente.set_script(oyente_script)
	root.add_child(oyente)
	# Touch down + drag: origin and stick must be the delivered position
	# passed through the helper (ct_inv), with the delta saturated to the radius.
	var pos_toque := Vector2(270, 480)
	var toque := InputEventScreenTouch.new()
	toque.index = 0
	toque.pressed = true
	toque.position = pos_toque
	Input.parse_input_event(toque)
	await process_frame
	var arrastre := InputEventScreenDrag.new()
	arrastre.index = 0
	arrastre.position = Vector2(270, 450)
	Input.parse_input_event(arrastre)
	await process_frame
	var capt: Array = oyente.get("capturas")
	_exige(capt.size() == 2, "T12b: el oyente no capturó los 2 events táctiles (%d)" % capt.size())
	if capt.size() == 2:
		var cap_toque: Array = capt[0]
		var cap_arrastre: Array = capt[1]
		var d_toque: Vector2 = cap_toque[0]
		var d_arrastre: Vector2 = cap_arrastre[0]
		var origin_expected: Vector2 = (cap_toque[1] as Transform2D).affine_inverse() * d_toque
		var origin_real: Vector2 = joystick.get("_origin")
		_exige(origin_real.is_equal_approx(origin_expected), \
				"T12b: el origin del joystick no es ct_inv * posición entregada (real %s, esperado %s)" \
				% [origin_real, origin_expected])
		var stick_expected: Vector2 = (cap_arrastre[1] as Transform2D).affine_inverse() * d_arrastre - origin_expected
		if stick_expected.length() > radius:
			stick_expected = stick_expected.normalized() * radius
		var stick_real: Vector2 = joystick.get("_stick")
		_exige(stick_real.is_equal_approx(stick_expected), \
				"T12b: el stick del joystick no es el delta entregado en espacio canvas (real %s, esperado %s)" \
				% [stick_real, stick_expected])
		var dir_esperada: Vector2 = stick_expected / radius
		var dir_real: Vector2 = joystick.get("direccion")
		_exige(dir_real.is_equal_approx(dir_esperada), \
				"T12b: la dirección no es stick/radius en espacio canvas (real %s, esperada %s)" \
				% [dir_real, dir_esperada])
	# (c) Mouse-web path: direct _input_ratón (is_web is not falseable here and
	# the direct call does not pass through the input pipeline). Synchronous region:
	# the ct re-read here is the one the script will see on each call.
	joystick.call("reiniciar")
	var ct_c: Transform2D = joystick.get_viewport().get_canvas_transform()
	var ct_c_inv := ct_c.affine_inverse()
	var pos_arrastre := Vector2(270, 450)
	var m_button := InputEventMouseButton.new()
	m_button.button_index = MOUSE_BUTTON_LEFT
	m_button.pressed = true
	m_button.position = pos_toque
	joystick.call("_input_ratón", m_button)
	var origin_ratón: Vector2 = joystick.get("_origin")
	_exige(origin_ratón.is_equal_approx(ct_c_inv * pos_toque), \
			"T12c: el origin del ratón-web no es ct_inv * posición (real %s, esperado %s)" \
			% [origin_ratón, ct_c_inv * pos_toque])
	var m_mueve := InputEventMouseMotion.new()
	m_mueve.position = pos_arrastre
	joystick.call("_input_ratón", m_mueve)
	var stick_ratón_esperado: Vector2 = ct_c_inv * pos_arrastre - origin_ratón
	if stick_ratón_esperado.length() > radius:
		stick_ratón_esperado = stick_ratón_esperado.normalized() * radius
	var stick_ratón: Vector2 = joystick.get("_stick")
	_exige(stick_ratón.is_equal_approx(stick_ratón_esperado), \
			"T12c: el stick del ratón-web no es el delta en espacio canvas (real %s, esperado %s)" \
			% [stick_ratón, stick_ratón_esperado])
	var m_suelta := InputEventMouseButton.new()
	m_suelta.button_index = MOUSE_BUTTON_LEFT
	m_suelta.pressed = false
	m_suelta.position = pos_arrastre
	joystick.call("_input_ratón", m_suelta)
	_exige(joystick.get("direccion") == Vector2.ZERO, \
			"T12c: soltar el botón no reseteó la dirección (%s)" % str(joystick.get("direccion")))
	# Limfooterza.
	oyente.queue_free()
	_gs.call("set_state", 0)
	main.queue_free()
	await process_frame

## (a) Unit test of the conversion with synthetic transforms: the headless
## scale is 1 (identity) and the offset is not reproducible headless
## directly; scale 3 without offset and with offset exercise the
## window -> canvas math the fix applies (window 540x960 -> viewport 180x320:
## ventana (270,480) debe dar viewport (90,160)).
func _check_ventana_a_canvas_unitario(s: Object) -> void:
	var t_x3 := Transform2D(Vector2(3, 0), Vector2(0, 3), Vector2.ZERO)
	var r_x3 = s.call("ventana_a_canvas", Vector2(270, 480), t_x3)
	_exige(r_x3 is Vector2 and (r_x3 as Vector2).is_equal_approx(Vector2(90, 160)), \
			"T12a: ventana_a_canvas escala 3 sin offset dio %s (esperado (90,160))" % str(r_x3))
	# Escala 3 + offset x=90 (ventana más ancha, centrada): (270,480) -> (60,160).
	var t_x3_off := Transform2D(Vector2(3, 0), Vector2(0, 3), Vector2(90, 0))
	var r_off = s.call("ventana_a_canvas", Vector2(270, 480), t_x3_off)
	_exige(r_off is Vector2 and (r_off as Vector2).is_equal_approx(Vector2(60, 160)), \
			"T12a: ventana_a_canvas escala 3+offset dio %s (esperado (60,160))" % str(r_off))
	# Identity (headless/desktop without stretch): the position passes intact.
	var r_id = s.call("ventana_a_canvas", Vector2(123, 456), Transform2D())
	_exige(r_id is Vector2 and (r_id as Vector2) == Vector2(123, 456), \
			"T12a: ventana_a_canvas con identidad alteró la posición (%s)" % str(r_id))
	# Round trip: transform * ventana_a_canvas(p) == p (no drift).
	var r_rt = s.call("ventana_a_canvas", Vector2(333, 777), t_x3_off)
	var rt: Vector2 = t_x3_off * (r_rt as Vector2) if r_rt is Vector2 else Vector2.ZERO
	_exige(r_rt is Vector2 and rt.is_equal_approx(Vector2(333, 777)), \
			"T12a: ida y vuelta ventana->canvas->ventana no cierra (%s)" % str(rt))

# --- cemetery bugfix (T10, S1-S4): ghost direction after the
# --- level panel, Scan_Beam ray origin, infinite background and real bosses.

func _check_cementerio() -> void:
	print("-- Bugfix cementerio (T10): S1 dirección, S2 rayo, S3 background, S4 bosses --")
	await _check_cementerio_s1()
	await _check_cementerio_s2()
	await _check_cementerio_s3()
	await _check_cementerio_s4_placa()
	await _check_cementerio_s4_nucleo()

## (S1) When the level panel closes the joystick direction must stay
## reset: the touch/mouse release occurring during the pause does not reach
## the joystick (pausable node), so the last direction stayed stuck and the
## player kept moving on resume. The panel is opened with the touch still
## held (no release sent, as in the real bug) and demanded: zero direction
## and quiet player without a new touch.
func _check_cementerio_s1() -> void:
	var plat: Node = root.get_node_or_null("Platform")
	if plat != null and "_touch_cache" in plat:
		plat.set("_touch_cache", true)
		plat.set("_cache_listo", true)
	var main = load("res://scenes/main.tscn").instantiate()
	main.set("run_seed", SEMILLA_FIJA)
	main.set("skip_menu", true)
	root.add_child(main)
	await process_frame
	await process_frame
	var joystick: Node = main.get_node_or_null("Joystick")
	var player: Node = main.get_node_or_null("Jugador")
	var panel: Node = main.get_node_or_null("PanelNivel")
	if joystick == null or player == null or panel == null:
		fallos.append("cementerio S1: main.tscn sin Joystick/Jugador/PanelNivel")
		main.queue_free()
		_gs.call("set_state", 0)
		await process_frame
		return
	player.set("invulnerable", true)
	_gs.call("new_run", SEMILLA_FIJA)
	await process_frame
	# Touch + drag up: the joystick registers direction and the
	# player starts moving (the touch stays HELD on purpose).
	var toque := InputEventScreenTouch.new()
	toque.index = 0
	toque.pressed = true
	toque.position = Vector2(90.0, 160.0)
	Input.parse_input_event(toque)
	var arrastre := InputEventScreenDrag.new()
	arrastre.index = 0
	arrastre.position = Vector2(90.0, 40.0)
	Input.parse_input_event(arrastre)
	await process_frame
	_exige(joystick.get("direccion").length() > 0.5, \
			"S1: el joystick no registró el arrastre de prueba")
	# The level panel opens with the touch still held; the release during
	# the pause is not sent (it is exactly the event lost in the bug).
	_gs.call("gain_xp", int(_gs.call("xp_necesaria")))
	await process_frame
	_exige(bool(panel.call("is_open")), "S1: el panel no se abrió al raise de level")
	panel.call("aceptar_primera_para_prueba")
	await process_frame
	_exige(bool(_gs.call("jugando")), "S1: el juego no se reanudó tras aceptar la mejora")
	# (a) The joystick direction must stay at zero (before the fix it stuck).
	_exige(joystick.get("direccion") == Vector2.ZERO, \
			"S1: la dirección del joystick persiste tras close el panel (%s)" % str(joystick.get("direccion")))
	# (b) Without a new touch, the player must not move.
	var pos_cierre: Vector2 = player.global_position
	await _cementerio_frames(panel, 30)
	var deriva: float = pos_cierre.distance_to(player.global_position)
	_exige(deriva < 0.5, \
			"S1: el player sigue avanzando tras close el panel (deriva %.1f px)" % deriva)
	_gs.call("set_state", 0)
	main.queue_free()
	await process_frame

## (S2) The Scan_Beam ray origin must follow the player while the ray
## is active (before it was fixed to the fire position). Deterministic fire
## without tree ticks between steps: enemy at 40 px, manual shot, move the
## player 120 px and check the origin updated.
func _check_cementerio_s2() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	main.set("run_seed", SEMILLA_FIJA)
	main.set("skip_menu", true)
	root.add_child(main)
	await process_frame
	await process_frame
	var player: Node = main.get_node_or_null("Jugador")
	var spawner: Node = main.get_node_or_null("Spawner")
	var arsenal: Node = null
	if player != null:
		arsenal = player.get_node_or_null("Arsenal")
	if player == null or arsenal == null or spawner == null:
		fallos.append("cementerio S2: main.tscn sin Jugador/Arsenal/Spawner")
		main.queue_free()
		_gs.call("set_state", 0)
		await process_frame
		return
	player.set("invulnerable", true)
	_exige(arsenal.call("add_weapon", load("res://resources/weapons/scan_beam.tres")), \
			"S2: no se pudo add Scan_Beam al arsenal")
	# Enemy inside the beam range (range 140): worm at 40 px.
	var enemy: Node2D = spawner.call("_spawnear", "worm", false, \
			player.global_position + Vector2(40.0, 0.0))
	_exige(enemy != null, "S2: no se pudo spawnear el enemy de prueba")
	# Deterministic fire: cooldown to 0 and one manual tick (no tree ticks).
	for a in arsenal.get("weapons"):
		a["cooldown"] = 0.0
	arsenal.call("_physics_process", 1.0 / 60.0)
	var rayo: Line2D = arsenal.get("_rayo")
	_exige(rayo != null and rayo.visible, "S2: el rayo no quedó visible tras disparar")
	if rayo == null or not rayo.visible or rayo.points.size() != 2:
		main.queue_free()
		_gs.call("set_state", 0)
		await process_frame
		return
	var pos_antigua: Vector2 = player.global_position
	_exige((rayo.points[0] as Vector2).distance_to(pos_antigua) < 0.5, \
			"S2: el origin del rayo no arrancó en el player")
	# Move the player 120 px and advance another tick with the beam still active.
	player.global_position = pos_antigua + Vector2(120.0, 0.0)
	arsenal.call("_physics_process", 0.01)
	_exige(float(arsenal.get("_rayo_t")) > 0.0, \
			"S2: el rayo expiró antes de la comprobación")
	var nueva_pos: Vector2 = player.global_position
	_exige((rayo.points[0] as Vector2).distance_to(nueva_pos) < 0.5, \
			"S2: el origin del rayo no sigue al player (origin %s, player %s)" \
			% [str(rayo.points[0]), str(nueva_pos)])
	main.queue_free()
	_gs.call("set_state", 0)
	await process_frame

## (S3) The background TileMap must follow the player: after moving it 2000 px (and a
## second movement), the painted area must keep covering it and the node must
## stay quantized to the tile grid. Before the fix the TileMap was
## finite and outside the painted area the game played without background.
func _check_cementerio_s3() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	main.set("run_seed", SEMILLA_FIJA)
	main.set("skip_menu", true)
	root.add_child(main)
	await process_frame
	await process_frame
	var mapa: TileMap = main.get_node_or_null("Fondo")
	var player: Node = main.get_node_or_null("Jugador")
	var panel: Node = main.get_node_or_null("PanelNivel")
	if mapa == null or player == null:
		fallos.append("cementerio S3: main.tscn sin Fondo/Jugador")
		main.queue_free()
		_gs.call("set_state", 0)
		await process_frame
		return
	player.set("invulnerable", true)
	_exige(mapa.tile_set != null, "S3: el Fondo no has tile_set")
	if mapa.tile_set == null:
		main.queue_free()
		_gs.call("set_state", 0)
		await process_frame
		return
	var tsz: Vector2i = mapa.tile_set.tile_size
	# (a) Move the player 2000 px right: the background must follow it.
	player.global_position += Vector2(2000.0, 0.0)
	await _cementerio_frames(panel, 12)
	_exige(_cementerio_cubre_player(mapa, player, tsz), \
			"S3: el background no cubre al player tras moverlo 2000 px (player en %s, mapa en %s)" \
			% [str(player.global_position), str(mapa.position)])
	_exige(is_equal_approx(fmod(mapa.position.x, float(tsz.x)), 0.0) \
				and is_equal_approx(fmod(mapa.position.y, float(tsz.y)), 0.0), \
			"S3: el TileMap de background no queda cuantizado a la rejilla de tiles (%s)" % str(mapa.position))
	# (b) Segundo movimiento (to arriba): debe seguir cubriendo.
	player.global_position += Vector2(0.0, -1500.0)
	await _cementerio_frames(panel, 12)
	_exige(_cementerio_cubre_player(mapa, player, tsz), \
			"S3: el background no cubre al player tras el segundo movimiento")
	_gs.call("set_state", 0)
	main.queue_free()
	await process_frame

## Waits n frames accepting upgrades if the level panel opens (the test
## must not depend on the run's level-up pace).
func _cementerio_frames(panel: Node, n: int) -> void:
	for i in n:
		if panel != null and bool(panel.call("is_open")):
			panel.call("aceptar_primera_para_prueba")
		await process_frame

## true if the player cell falls inside the painted cell range.
func _cementerio_cubre_player(mapa: TileMap, player: Node, tsz: Vector2i) -> bool:
	if tsz.x <= 0 or tsz.y <= 0:
		return false
	var usadas: Array = mapa.get_used_cells(0)
	if usadas.is_empty():
		return false
	var min_x := 2147483647
	var max_x := -2147483648
	var min_y := 2147483647
	var max_y := -2147483648
	for c in usadas:
		min_x = mini(min_x, int((c as Vector2i).x))
		max_x = maxi(max_x, int((c as Vector2i).x))
		min_y = mini(min_y, int((c as Vector2i).y))
		max_y = maxi(max_y, int((c as Vector2i).y))
	var local: Vector2 = player.global_position - mapa.global_position
	var cx := int(floorf(local.x / float(tsz.x)))
	var cy := int(floorf(local.y / float(tsz.y)))
	return cx >= min_x and cx <= max_x and cy >= min_y and cy <= max_y

## (S4) Reproduction in the real scene: placa_base stage with fixed seed — the
## minute-4 ransomware miniboss must spawn and ACTIVATE for real (node
## inside the tree, active and visible, health > 0, elite) and the HUD boss bar
## must show (not just the isolated spawner logic).
func _check_cementerio_s4_placa() -> void:
	_gs.call("set_state", 0)
	var main = load("res://scenes/main.tscn").instantiate()
	main.set("run_seed", SEMILLA_FIJA)
	main.set("skip_menu", true)
	root.add_child(main)
	await process_frame
	await process_frame
	var player: Node = main.get_node_or_null("Jugador")
	var spawner: Node = main.get_node_or_null("Spawner")
	var panel: Node = main.get_node_or_null("PanelNivel")
	if player == null or spawner == null:
		fallos.append("cementerio S4 placa: main.tscn sin Jugador/Spawner")
		main.queue_free()
		_gs.call("set_state", 0)
		await process_frame
		return
	player.set("invulnerable", true)
	var mini: Array = []
	if spawner.has_signal("miniboss_spawn"):
		spawner.connect("miniboss_spawn", func(n: Node) -> void: mini.append(n))
	Engine.time_scale = TIME_SCALE_PRUEBA
	var t0 := Time.get_ticks_msec()
	while float(_gs.get("time")) < 4.5 * 60.0 and mini.is_empty():
		if (Time.get_ticks_msec() - t0) / 1000.0 > LIMITE_PARED_S:
			fallos.append("cementerio S4 placa: no se llegó al minuto 4.5 en %.0f s reales" % LIMITE_PARED_S)
			break
		if panel != null and bool(panel.call("is_open")):
			panel.call("aceptar_primera_para_prueba")
		await process_frame
	Engine.time_scale = 1.0
	_exige(not mini.is_empty(), \
			"S4: el miniboss de placa_base no spawnó (minuto 4, seed fija)")
	if not mini.is_empty():
		var mb: Node = mini[0]
		_exige(mb.is_inside_tree(), "S4: el miniboss no está dentro del árbol de la escena")
		_exige(mb.is_visible_in_tree() and mb.is_processing(), \
				"S4: el miniboss no está active/visible (visible=%s, procesando=%s)" \
				% [str(mb.is_visible_in_tree()), str(mb.is_processing())])
		_exige(float(mb.get("health")) > 0.0, "S4: el miniboss has health <= 0")
		_exige(str(mb.get("type")) == "ransomware", \
				"S4: el miniboss inesperado es %s" % str(mb.get("type")))
		_exige(bool(mb.get("es_elite")), "S4: el miniboss no es élite")
		# HUD miniboss bar (main.gd wires miniboss_spawn to the HUD).
		var hud: Node = main.get_node_or_null("HUD")
		var row: Node = hud.get_node_or_null("%BossRow") if hud != null else null
		_exige(row != null and row.is_visible_in_tree(), \
				"S4: la bar de miniboss del HUD no se mostró")
		var bar: ProgressBar = hud.get_node_or_null("%BossBar") if hud != null else null
		_exige(bar != null and bar.is_visible_in_tree() and bar.value > 0.0, \
				"S4: la bar de miniboss del HUD no refleja health (%.1f)" \
				% (bar.value if bar != null else -1.0))
	main.queue_free()
	_gs.set("stage_solicitada", -1)
	_gs.call("set_state", 0)
	await process_frame

## (Web start-screen bugfix) The HUD node (CanvasLayer of main.tscn) never
## hid: in MENU, stage selection and results its bars (health, XP,
## scan, infection, kills, boss row) were drawn over the menu
## texts (user report: "the texts overlap"). The HUD must only
## be visible during the run (JUGANDO and PAUSA: with the level panel
## open the game is paused, but the HUD stays visible under the panel).
## After instantiating main.tscn in MENU: the HUD and its health/scan row are NOT
## visible; starting the run (JUGANDO) makes them visible; returning to the menu
## (volver_al_menu) or finishing (finalizar -> FIN) hides them again.
func _check_hud_visibilidad() -> void:
	print("-- Bugfix pantalla de inicio: visibilidad del HUD por estado --")
	_gs.call("set_state", 0) # MENU
	_gs.set("stage_solicitada", -1) # main arranca con el menú, no con stage fija
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var hud: CanvasLayer = main.get_node_or_null("HUD")
	_exige(hud != null, "main.tscn sin node HUD")
	if hud == null:
		main.queue_free()
		_gs.call("set_state", 0)
		await process_frame
		return
	var health_bar: Control = hud.get_node_or_null("%HealthBar")
	# UI Kit v2 (T2, S5): scan is no longer a bar (it is %% in text); the
	# second reference bar is the infection one (segmented).
	var bar_seg: Control = hud.get_node_or_null("%InfectionBar")
	_exige(health_bar != null and bar_seg != null, "HUD sin %HealthBar/%InfectionBar")
	# (a) MENU: the HUD and its health row must not be visible (their
	# bars were drawn over the menu texts: the reported bug).
	_exige(not hud.visible, "en MENÚ el HUD sigue visible (sus bars se dibujan sobre el menú)")
	_exige(not health_bar.is_visible_in_tree(), "en MENÚ la row de health del HUD es visible")
	_exige(not bar_seg.is_visible_in_tree(), "en MENÚ la bar de infección del HUD es visible")
	# (b) JUGANDO: the HUD and its bars must be visible.
	main.call("choose_stage", 0)
	await process_frame
	_exige(bool(_gs.call("jugando")), "choose_stage(0) no inició la run")
	_exige(hud.visible, "en JUGANDO el HUD no es visible")
	_exige(health_bar.is_visible_in_tree() and bar_seg.is_visible_in_tree(), \
			"en JUGANDO las bars de health/infección no son visibles")
	# (c) Return to the menu from the run: the HUD must hide again.
	_gs.call("volver_al_menu")
	await process_frame
	_exige(not hud.visible, "volver_al_menu no ocultó el HUD")
	# (d) Run end (FIN state): the HUD must hide too.
	main.call("choose_stage", 0)
	await process_frame
	_exige(hud.visible, "el HUD no volvió a verse al reiniciar la run")
	_gs.call("finalizar")
	await process_frame
	_exige(not hud.visible, "finalizar (estado FIN) no ocultó el HUD")
	# Limfooterza.
	main.queue_free()
	_gs.set("stage_solicitada", -1)
	_gs.call("set_state", 0)
	await process_frame

# --- cemetery bugfix-playtest2 (T11, S1-S3): raw keys in the
# --- menu screens and enemies "disappearing" in the Cloud stage.

const SEMILLA_NUBE := 31415 # seed fija de la simulación diagnóstica de Nube
## Deaths emitted by the death signal during simulation S2 (accumulated by
## _cementerio2_on_death; compared with GameState.kills at the end).
var _s2_deaths_total := 0
## instance_id of the enemies that emitted death during simulation S2
## (consumed when the node returns to the pool, to demand one death per exit).
var _s2_muertos := {}

func _check_cementerio2() -> void:
	print("-- Bugfix playtest2 (T11): S1 text crudo en menús, S2 desapariciones en Nube --")
	await _check_cementerio2_s1()
	await _check_cementerio2_s2()

## (S1) The user reported "fix the start screen": the menu and boot
## showed the RAW KEYS (GAME_TITLE, MENU_PLAY, ...) because Godot does not
## auto-translate scene text. No Label/Button of the UI scenes
## must stay with a text equal to a translations.csv key, and the menu
## must show the translated title.
func _check_cementerio2_s1() -> void:
	var claves := _cementerio2_claves_traduccion()
	_exige(not claves.is_empty(), "S1: no se pudieron leer las claves de translations/translations.csv")
	if claves.is_empty():
		return
	var escenas: Array[String] = [
			"res://scenes/boot.tscn",
			"res://scenes/ui/menu.tscn",
			"res://scenes/ui/stage_select.tscn",
			"res://scenes/ui/results.tscn",
			"res://scenes/hud.tscn",
			"res://scenes/level_up_panel.tscn",
	]
	for path in escenas:
		if not ResourceLoader.exists(path):
			fallos.append("S1: falta " + path)
			continue
		var node: Node = load(path).instantiate()
		root.add_child(node)
		await process_frame
		_cementerio2_text_crudo(node, path, claves)
		if path == "res://scenes/ui/menu.tscn":
			# Spot-check of the literal user report: the menu title must be
			# the translated text, not the key. The mock title is painted in
			# two lines (uppercase: %Title + %Title2), so the joined text is
			# compared against the translated key, whitespace-normalized.
			var title: Label = node.get_node_or_null("%Title")
			var title2: Label = node.get_node_or_null("%Title2")
			var unido := str(title.text if title != null else "") + " " \
					+ str(title2.text if title2 != null else "")
			var esperado := str(tr("GAME_TITLE"))
			unido = unido.strip_edges()
			esperado = esperado.strip_edges()
			while "  " in unido:
				unido = unido.replace("  ", " ")
			while "  " in esperado:
				esperado = esperado.replace("  ", " ")
			_exige(title != null and title2 != null and unido.to_upper() == esperado.to_upper() \
					and not unido.contains("GAME_TITLE"), \
					"S1: el menú no muestra el título traducido (%s)" \
					% (unido if unido != "" else "sin node %Title/%Title2"))
		node.queue_free()
		await process_frame

## translations.csv keys (first column; keys are simple tokens,
## quoted fields with commas do not affect the comma split).
func _cementerio2_claves_traduccion() -> Dictionary:
	var claves := {}
	var path := "res://translations/translations.csv"
	if not FileAccess.file_exists(path):
		return claves
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return claves
	var primera := true
	while not f.eof_reached():
		var linea: String = f.get_line()
		if linea.is_empty():
			continue
		if primera:
			primera = false # encabezado "keys,es,en"
			continue
		var clave: String = linea.get_slice(",", 0).strip_edges()
		if clave != "":
			claves[clave] = true
	return claves

## Recursive: no Label/Button/RichTextLabel with text equal to a key.
func _cementerio2_text_crudo(node: Node, path: String, claves: Dictionary) -> void:
	var text := ""
	if node is Label:
		text = (node as Label).text
	elif node is Button:
		text = (node as Button).text
	elif node is RichTextLabel:
		text = (node as RichTextLabel).text
	if text != "" and claves.has(text):
		fallos.append("S1: %s node '%s' muestra la clave cruda '%s'" % [path, node.name, text])
	for h in node.get_children():
		_cementerio2_text_crudo(h, path, claves)

## (S2) The user reported "I am at level 3 and enemies disappear without
## having killed them". Stage 3 (Cloud) has a roster dominated by Popup, whose
## visible/hidden cycle (1.4 s / 0.9 s) is by design. Diagnosis with evidence:
## Cloud simulation with fixed seed tracking the population per type and every
## node that disappears WITHOUT emitting death (returned to pool, freed, hidden or
## out of grid). Demanded:
##   (a) no enemy returns to the pool without having emitted death (rules out
##       wrong returns by density/distance/events and recycling);
##   (b) no non-popup enemy stays out of grid or invisible;
##   (c) the Popup cycle is observed alternating (it is the reported disappearance);
##   (d) legibility: a hidden Popup is a semitransparent GHOST (never
##       invisible) and each death emits its signal (deaths == GameState.kills).
## T12/S1: the tracking is PRE-CONNECTED to all sub-pool instances
## before the simulation (lazy wiring at first observation
## lost death emissions earlier than the node's first sample) and the
## simulation is deterministic fixed-step (T12/S3, without real pacing).
func _check_cementerio2_s2() -> void:
	_gs.call("set_state", 0)
	_gs.set("stage_solicitada", 2) # stage 3 de la campaña: Nube
	var main = load("res://scenes/main.tscn").instantiate()
	main.set("run_seed", SEMILLA_NUBE)
	main.set("skip_menu", true)
	# The engine freezes IMMEDIATELY (choose_stage resumes the tree in
	# set_state): any engine frame before the fixed step would move the
	# enemies and would advance time with the real delta (pacing) and break the
	# reproducibilidad (T12/S3).
	root.add_child(main)
	_sim_congelar()
	await process_frame
	await process_frame
	var player: Node = main.get_node_or_null("Jugador")
	var pools: Node = main.get_node_or_null("Enemigos/Pool")
	var spawner: Node = main.get_node_or_null("Spawner")
	var panel: Node = main.get_node_or_null("PanelNivel")
	if player == null or pools == null or spawner == null:
		fallos.append("S2: main.tscn sin Jugador/Enemigos/Pool/Spawner")
		_sim_descongelar()
		main.queue_free()
		_gs.set("stage_solicitada", -1)
		_gs.call("set_state", 0)
		await process_frame
		return
	player.set("invulnerable", true)
	var grid = main.get("grid")
	var totales_antes := {}
	for type in pools.call("types"):
		var sub_antes: Node = pools.get_node_or_null("Pool_" + str(type))
		totales_antes[str(type)] = int(sub_antes.get("total")) if sub_antes != null else -1
	# --- Tracking harness ---------------------------------------------------
	var en_uso_antes := {} # instance_id -> {"type": String, "node": Node}
	var devueltos_sin_death: Array = []
	var invisibles: Array = []
	var fuera_rejilla: Array = []
	var fantasma_invalido: Array = []
	var pop_max := {}
	var muestras_hidden := 0
	var muestras_visible := 0
	_s2_muertos.clear()
	_s2_deaths_total = 0
	# PRE-CONNECTION (T12/S1): the death signal is wired to ALL sub-pool
	# instances BEFORE the simulation. The previous lazy tracking
	# (connecting at the node's first observation) lost emissions of
	# enemies that died before their first sample (spawn + death in the
	# same frame): "deaths with signal != kills" and pool returns
	# unjustly flagged without death.
	for type_pre in pools.call("types"):
		var sub_pre: Node = pools.get_node_or_null("Pool_" + str(type_pre))
		if sub_pre == null:
			continue
		var nodes_pre: Array = (sub_pre.get("_libres") as Array).duplicate()
		nodes_pre.append_array(sub_pre.call("nodes_in_use"))
		for e_pre in nodes_pre:
			e_pre.connect("death", _cementerio2_on_death.bind(e_pre))
	# Deterministic simulation (T12/S3): the engine already runs frozen since
	# add_child; steps are driven by hand with PASO_FIJO and the usage
	# sampling is taken per batch. The first engine frame after freezing gives
	# GameState (ALWAYS) a residual delta of real pacing: time/infection are
	# re-zeroed (new_run left them at 0) so the fixed step
	# starts from a reproducible state.
	_gs.set("time", 0.0)
	_gs.set("infection", 0.0)
	_sim_recompute_nodes()
	var t0 := Time.get_ticks_msec()
	var ultimo_seg := -1
	var pasos := 0
	var limite_pasos := 360 * 60 + 600
	while float(_gs.get("time")) < 360.0:
		if (Time.get_ticks_msec() - t0) / 1000.0 > 600.0 or pasos >= limite_pasos:
			fallos.append("S2: la simulación de Nube no llegó a 360 s de juego en 600 s reales")
			break
		if panel != null and bool(panel.call("is_open")):
			panel.call("aceptar_primera_para_prueba")
			paused = true # close_panel_level reanuda el árbol; se vuelve a congelar
		if not bool(_gs.call("jugando")):
			break # FIN: la run ya no avanza
		for i in PASOS_POR_FRAME:
			_sim_paso()
			pasos += 1
			if pasos >= limite_pasos or not bool(_gs.call("jugando")):
				break
		var en_uso := {}
		var pop := {}
		for type in pools.call("types"):
			var sub: Node = pools.get_node_or_null("Pool_" + str(type))
			if sub == null:
				continue
			for e in sub.call("nodes_in_use"):
				var id: int = e.get_instance_id()
				var type_e: String = str(e.get("type"))
				en_uso[id] = {"type": type_e, "node": e}
				pop[type_e] = int(pop.get(type_e, 0)) + 1
				if bool(e.call("esta_muerto")):
					continue # MRIENDO: su death ya quedó señalizada
				var sprite: AnimatedSprite2D = e.get("_sprite")
				if sprite != null and not sprite.visible:
					invisibles.append({"type": type_e, "t": roundf(float(_gs.get("time")))})
				var en_grid: bool = grid != null and grid.consultar_circulo(e.global_position, 1.0).has(e)
				if type_e == "popup":
					if en_grid:
						muestras_visible += 1
					else:
						muestras_hidden += 1
						var alfa: float = sprite.modulate.a if sprite != null else -1.0
						if sprite == null or not sprite.visible or alfa > 0.5:
							fantasma_invalido.append({"t": roundf(float(_gs.get("time"))), "alfa": alfa})
				elif not en_grid:
					fuera_rejilla.append({"type": type_e, "t": roundf(float(_gs.get("time")))})
		# Population per type (maximum observed).
		var t_juego: float = float(_gs.get("time"))
		if int(t_juego) != ultimo_seg:
			ultimo_seg = int(t_juego)
			for type_p in pop:
				pop_max[type_p] = maxi(int(pop_max.get(type_p, 0)), int(pop[type_p]))
		# Exits of usage: was there a death explaining them?
		for id_salida in en_uso_antes:
			if en_uso.has(id_salida):
				continue
			if _s2_muertos.has(id_salida):
				_s2_muertos.erase(id_salida) # death consumida (node reutilizable)
			else:
				devueltos_sin_death.append({"type": en_uso_antes[id_salida]["type"], "t": roundf(t_juego)})
		en_uso_antes = en_uso
		await process_frame
	_sim_descongelar()
	# The pool does not change size and no node in use was freed.
	var totales_ok := true
	for type in pools.call("types"):
		var sub: Node = pools.get_node_or_null("Pool_" + str(type))
		if sub != null and int(sub.get("total")) != int(totales_antes.get(str(type), -1)):
			totales_ok = false
	var invalidos := 0
	for id_fin in en_uso_antes:
		if not is_instance_valid(en_uso_antes[id_fin]["node"]):
			invalidos += 1
	# --- Evidence report ---------------------------------------------------
	var types_spawnidos: Dictionary = spawner.call("types_spawnidos")
	print("   S2 nube (seed %d, %.0f s de juego): población máx por type %s"
			% [SEMILLA_NUBE, float(_gs.get("time")), JSON.stringify(pop_max)])
	print("   S2 nube: spawns por type %s | deaths con señal %d (kills registradas %d)"
			% [JSON.stringify(types_spawnidos), _s2_deaths_total, int(_gs.get("kills"))])
	print("   S2 nube: cycle popup %d muestras hidden / %d visible | sprites invisibles %d | popups hidden sin fantasma %d | no-popup fuera de rejilla %d | devueltos al pool sin death %d"
			% [muestras_hidden, muestras_visible, invisibles.size(), fantasma_invalido.size(), fuera_rejilla.size(), devueltos_sin_death.size()])
	# --- Exigencia -------------------------------------------------------------
	_exige(devueltos_sin_death.is_empty(), \
			"S2: %d enemies volvieron al pool SIN emitir death (desaparición sin death): %s" \
			% [devueltos_sin_death.size(), JSON.stringify(devueltos_sin_death.slice(0, 6))])
	_exige(fuera_rejilla.is_empty(), \
			"S2: enemies no-popup aparecieron fuera de la rejilla: %s" % JSON.stringify(fuera_rejilla.slice(0, 6)))
	_exige(invisibles.is_empty(), \
			"S2: %d muestras de enemy con el sprite invisible (lo que el usuario percibe como 'desaparece'): %s" \
			% [invisibles.size(), JSON.stringify(invisibles.slice(0, 6))])
	_exige(muestras_hidden > 0 and muestras_visible > 0, \
			"S2: el cycle del Popup no se observó alternando (hidden %d, visible %d)" % [muestras_hidden, muestras_visible])
	_exige(fantasma_invalido.is_empty(), \
			"S2: popups hidden que no son fantasma semitransparente: %s" % JSON.stringify(fantasma_invalido.slice(0, 6)))
	_exige(_s2_deaths_total == int(_gs.get("kills")), \
			"S2: deaths con señal %d != kills registradas %d (death silenciosa)" % [_s2_deaths_total, int(_gs.get("kills"))])
	_exige(totales_ok and invalidos == 0, \
			"S2: el pool cambió de tamaño o liberó nodes durante la simulación")
	# Limfooterza.
	main.queue_free()
	_gs.set("stage_solicitada", -1)
	_gs.call("set_state", 0)
	await process_frame

## Wire of the death signal of simulation S2: accumulates the total deaths and
## marks the node (every pool return must have a death explaining it).
func _cementerio2_on_death(_type: String, _pos: Vector2, _es_elite: bool, node: Node) -> void:
	_s2_deaths_total += 1
	_s2_muertos[node.get_instance_id()] = true

# --- T12 (S1): death integrity — EVERY death passes through morir() ----------

## Rule: every enemy death passes through EnemyBase.morir() -> death signal ->
## GameState.register_kill() + gems (grupo "gems".soltar). La matriz mata
## each of the 6 types per each damage source available against enemies
## (the 5 weapon modes + the 2 area effects of items) and demands: death signal
## exactly once (with its type), +1 kill and +1 gem at the enemy's
## position. The Spark is pure FX (no damage) and contact damages the player
## (not enemies): none damages enemies and none enters the matrix. Besides
## checks the idempotency of double damage in the same frame (one death,
## one signal, one kill, one gem) and the spawn + death in the same
## frame window (the one the check's lazy tracking lost).
const FUENTES_DANO_T12: Array = [
	{"name": "projectile", "weapon": "res://resources/weapons/ping_exe.tres"},
	{"name": "strike", "weapon": "res://resources/weapons/sudo_strike.tres"},
	{"name": "ring", "weapon": "res://resources/weapons/firewall_dll.tres"},
	{"name": "wave", "weapon": "res://resources/weapons/pulso_emp.tres"},
	{"name": "rayo", "weapon": "res://resources/weapons/scan_beam.tres"},
	{"name": "drone", "weapon": "res://resources/weapons/antivirus_drone.tres"},
	{"name": "defrag", "item": "defrag"},
	{"name": "formatear", "item": "formatear"},
]

func _check_integridad_death() -> void:
	print("-- T12/S1: integridad de la death (señal + kill + gem por fuente) --")
	_gs.call("set_state", 0)
	_gs.set("stage_solicitada", 0)
	var main = load("res://scenes/main.tscn").instantiate()
	main.set("run_seed", SEMILLA_FIJA)
	main.set("skip_menu", true)
	# The engine freezes IMMEDIATELY after instantiating the scene:
	# choose_stage (in _ready) leaves the campaign stage active and resumes the
	# tree (set_state JUGANDO), so warm-up frames would spawn
	# enemies by minimum density and contaminate the kills/gems count
	# (and their mas_cercano would steal targets from the test enemies).
	root.add_child(main)
	_sim_congelar()
	await process_frame
	await process_frame
	var player: Node = main.get_node_or_null("Jugador")
	var spawner: Node = main.get_node_or_null("Spawner")
	var pools: Node = main.get_node_or_null("Enemigos/Pool")
	var grid: Node = main.get_node_or_null("Grid")
	var items: Node = main.get_node_or_null("Objetos")
	var gems_real: Node = main.get_node_or_null("Gemas")
	var arsenal: Node = player.get_node_or_null("Arsenal") if player != null else null
	if player == null or spawner == null or pools == null or grid == null \
			or items == null or gems_real == null or arsenal == null:
		fallos.append("T12: main.tscn sin nodes para la comprobación de integridad")
		_sim_descongelar()
		main.queue_free()
		_gs.set("stage_solicitada", -1)
		_gs.call("set_state", 0)
		await process_frame
		return
	# Empty stage: the spawner does not interfere (only the test enemies exist).
	spawner.call("set_stage", load("res://scripts/systems/stage_data.gd").new())
	player.set("invulnerable", true)
	# Steps are driven by hand with _sim_paso (the engine runs frozen).
	_sim_recompute_nodes()
	# (0) End-to-end with the real gem: an enemy at 100 px (outside the 42 px magnet)
	# dies by beam -> the real Gems node gains exactly one gem.
	var gems_before_real: int = (gems_real.get("_gems") as Array).size()
	_check_gem_real(arsenal, pools, grid, player, gems_real, gems_before_real)
	# The real gem leaves from the "gems" group: its magnet pickup would contaminate
	# the per-source count (the stub below registers each drop).
	gems_real.remove_from_group("gems")
	var gems := Node2D.new()
	var stub := GDScript.new()
	stub.source_code = "extends Node2D\nvar soltadas: Array = []\nfunc soltar(pos: Vector2) -> void:\n\tsoltadas.append(pos)\n"
	stub.reload()
	gems.set_script(stub)
	gems.add_to_group("gems")
	root.add_child(gems)
	# (1) Matrix: 6 types x 8 damage sources.
	for type in TODOS_ENEMIGOS_FASE3:
		for fuente in FUENTES_DANO_T12:
			_check_death_por_fuente(type, fuente, player, pools, grid, arsenal, items, gems)
	# (2) Double damage in the same frame (idempotency).
	_check_doble_dano(pools, grid, player, arsenal, gems)
	# Limfooterza.
	_sim_descongelar()
	gems.queue_free()
	gems_real.add_to_group("gems")
	main.queue_free()
	_gs.set("stage_solicitada", -1)
	_gs.call("set_state", 0)
	await process_frame

## Equips only the indicated weapons (at max level, no cooldown): fires on
## the arsenal's first physics tick.
func _equip_weapons(arsenal: Node, paths: Array) -> void:
	var weapons := []
	for path in paths:
		var data = load(str(path))
		weapons.append({"data": data, "path": str(path), "level": data.max_level(), "cooldown": 0.0})
	arsenal.set("weapons", weapons)

## (0) End-to-end with the real gem (Gemas node of main.tscn, group "gems").
## Source: BEAM (beam aiming exact, no projectile fan) and enemy
## at 100 px: inside the beam range (140+) and outside the gem magnet (42 px)
## so the dropped gem is not picked during the check.
func _check_gem_real(arsenal: Node, pools: Node, grid: Node, player: Node,
		gems_real: Node, gems_before: int) -> void:
	var sub: Node = pools.get_node_or_null("Pool_worm")
	if sub == null:
		fallos.append("T12: sin sub-pool de worm para la gem real")
		return
	var e: Node2D = sub.call("request")
	if e == null:
		fallos.append("T12: el sub-pool de worm está agotado (gem real)")
		return
	var senal: Array = []
	e.connect("death", func(t: String, _p: Vector2, _el: bool) -> void: senal.append(t))
	var kills_before := int(_gs.get("kills"))
	var pos: Vector2 = player.global_position + Vector2(100.0, 0.0)
	e.call("reset", pos, {"health": 30.0, "speed": 0.0, "dano_contacto": 0.0,
			"grid": grid, "player": player, "pool": sub})
	_equip_weapons(arsenal, ["res://resources/weapons/scan_beam.tres"])
	var murio := false
	for i in 600:
		_sim_paso()
		if bool(e.call("esta_muerto")):
			murio = true
			break
	_exige(murio, "T12: el worm de la gem real no murió con rayo")
	_exige(senal.size() == 1, "T12: la gem real: la señal death no se emitió (%d veces)" % senal.size())
	_exige(int(_gs.get("kills")) == kills_before + 1, "T12: la gem real: la kill no se registró")
	var gems_after: int = (gems_real.get("_gems") as Array).size()
	_exige(gems_after == gems_before + 1, \
			"T12: la death no soltó una gem real (%d -> %d)" % [gems_before, gems_after])
	# The death sequence ends and the node returns to the pool (no leaks).
	for i in 60:
		_sim_paso()
	_exige(not (sub.call("nodes_in_use") as Array).has(e), \
			"T12: el worm de la gem real no volvió al pool")

## (1) One enemy type killed by one damage source: demands death signal
## once (with its type), +1 kill, +1 gem at the enemy's position and the
## node return to the pool after the death sequence.
func _check_death_por_fuente(type: String, fuente: Dictionary, player: Node,
		pools: Node, grid: Node, arsenal: Node, items: Node, gems: Node) -> void:
	var sub: Node = pools.get_node_or_null("Pool_" + type)
	if sub == null:
		fallos.append("T12: sin sub-pool para %s" % type)
		return
	var e: Node2D = sub.call("request")
	if e == null:
		fallos.append("T12: el sub-pool de %s está agotado" % type)
		return
	var senal: Array = []
	e.connect("death", func(t: String, _p: Vector2, _el: bool) -> void: senal.append(t))
	var kills_before := int(_gs.get("kills"))
	var gems_antes: int = (gems.get("soltadas") as Array).size()
	# Health 8 (the elite ransomware starts with x8: 64): the matrix tests the
	# per-source death flow, not the balance (real stats are covered by
	# _check_enemy). Immovable (speed 0) for deterministic position.
	var pos: Vector2 = player.global_position + Vector2(24.0, 0.0)
	e.call("reset", pos, {"health": 8.0, "speed": 0.0, "dano_contacto": 0.0,
			"grid": grid, "player": player, "pool": sub})
	var weapon: String = str(fuente.get("weapon", ""))
	if weapon != "":
		_equip_weapons(arsenal, [weapon])
	var name := "%s por %s" % [type, str(fuente.get("name"))]
	var murio := false
	for i in 900: # 15 s de juego a 60 Hz: presupuesto para cualquier fuente
		var item: String = str(fuente.get("item", ""))
		if item != "" and (items.call("active") as Array).is_empty():
			items.call("spawn_item", item, player.global_position)
		_sim_paso()
		if bool(e.call("esta_muerto")):
			murio = true
			break
	_exige(murio, "T12: %s no murió en 900 pasos" % name)
	_exige(senal.size() == 1, "T12: %s: la señal death se emitió %d veces (esperaba 1)" % [name, senal.size()])
	if senal.size() == 1:
		_exige(str(senal[0]) == type, "T12: %s: death emitió '%s'" % [name, senal[0]])
	_exige(bool(e.call("esta_muerto")), "T12: %s: esta_muerto() == false tras morir" % name)
	_exige(int(_gs.get("kills")) == kills_before + 1, \
			"T12: %s: la kill no se registró (+%d)" % [name, int(_gs.get("kills")) - kills_before])
	var soltadas: Array = gems.get("soltadas")
	_exige(soltadas.size() == gems_antes + 1, \
			"T12: %s: no se soltó gem (%d -> %d)" % [name, gems_antes, soltadas.size()])
	if soltadas.size() == gems_antes + 1:
		var pos_gem: Vector2 = soltadas[gems_antes]
		_exige(pos_gem.distance_to(pos) < 1.0, \
				"T12: %s: la gem cayó en %s (enemy en %s)" % [name, pos_gem, pos])
	# The node returns to the pool after the death sequence (no leaks).
	for i in 60:
		_sim_paso()
	_exige(not (sub.call("nodes_in_use") as Array).has(e), \
			"T12: %s: el node no volvió al pool" % name)

## (2) Double damage in the same frame: the death flow is idempotent — one
## death, one signal, one kill and one gem, even if the enemy receives several
## damages before anyone observes it (race window of the lazy tracking).
func _check_doble_dano(pools: Node, grid: Node, player: Node,
		arsenal: Node, gems: Node) -> void:
	var sub: Node = pools.get_node_or_null("Pool_worm")
	if sub == null:
		fallos.append("T12: sin sub-pool de worm para el doble daño")
		return
	# (a) Two consecutive lethal damages without any engine tick in between.
	var e: Node2D = sub.call("request")
	if e == null:
		fallos.append("T12: el sub-pool de worm está agotado (doble daño a)")
		return
	var senal_a: Array = []
	e.connect("death", func(t: String, _p: Vector2, _el: bool) -> void: senal_a.append(t))
	var kills_before := int(_gs.get("kills"))
	var gems_antes: int = (gems.get("soltadas") as Array).size()
	e.call("reset", player.global_position + Vector2(24.0, 0.0), {"health": 30.0,
			"speed": 0.0, "dano_contacto": 0.0, "grid": grid, "player": player, "pool": sub})
	var r1: bool = bool(e.call("receive_dano", 1000.0))
	var r2: bool = bool(e.call("receive_dano", 1000.0))
	_exige(r1, "T12 doble daño: el primer daño letal no devolvió true")
	_exige(not r2, "T12 doble daño: el segundo daño letal devolvió true (no es idempotente)")
	_exige(senal_a.size() == 1, "T12 doble daño: la señal se emitió %d veces (esperaba 1)" % senal_a.size())
	_exige(int(_gs.get("kills")) == kills_before + 1, "T12 doble daño: la kill no se registró")
	_exige((gems.get("soltadas") as Array).size() == gems_antes + 1, "T12 doble daño: no se soltó gem")
	# (b) Repeated morir() after the death: no second signal.
	e.call("morir")
	_exige(senal_a.size() == 1, "T12 doble daño: morir() repetido emitió otra señal")
	for i in 60:
		_sim_paso()
	# (c) Spawn + death in the same frame: the window in which the check's lazy
	# tracking lost signals (death before any observe
	# of the node). Signal, kill and gem are emitted without a single frame in between.
	var e2: Node2D = sub.call("request")
	if e2 == null:
		fallos.append("T12: el sub-pool de worm está agotado (doble daño c)")
		return
	var senal_c: Array = []
	e2.connect("death", func(t: String, _p: Vector2, _el: bool) -> void: senal_c.append(t))
	var kills_c := int(_gs.get("kills"))
	var gems_c: int = (gems.get("soltadas") as Array).size()
	e2.call("reset", player.global_position + Vector2(24.0, 0.0), {"health": 30.0,
			"speed": 0.0, "dano_contacto": 0.0, "grid": grid, "player": player, "pool": sub})
	e2.call("receive_dano", 1000.0) # sin _sim_paso en medio: mismo frame
	_exige(senal_c.size() == 1, "T12 doble daño: spawn+death en el mismo frame no emitió señal (%d)" % senal_c.size())
	_exige(int(_gs.get("kills")) == kills_c + 1, "T12 doble daño: spawn+death en el mismo frame no registró kill")
	_exige((gems.get("soltadas") as Array).size() == gems_c + 1, "T12 doble daño: spawn+death en el mismo frame no soltó gem")
	for i in 60:
		_sim_paso()
	# (d) Two ring weapons in the same physics tick: the first kills and the
	# second finds the enemy out of the grid (no double death).
	var e3: Node2D = sub.call("request")
	if e3 == null:
		fallos.append("T12: el sub-pool de worm está agotado (doble daño d)")
		return
	var senal_d: Array = []
	e3.connect("death", func(t: String, _p: Vector2, _el: bool) -> void: senal_d.append(t))
	var kills_d := int(_gs.get("kills"))
	var gems_d: int = (gems.get("soltadas") as Array).size()
	e3.call("reset", player.global_position + Vector2(24.0, 0.0), {"health": 10.0,
			"speed": 0.0, "dano_contacto": 0.0, "grid": grid, "player": player, "pool": sub})
	_equip_weapons(arsenal, ["res://resources/weapons/firewall_dll.tres", \
			"res://resources/weapons/great_firewall.tres"])
	arsenal.call("_physics_process", PASO_FIJO) # un solo tick: disparan las dos
	_exige(senal_d.size() == 1, "T12 doble daño: dos rings en el mismo tick produjeron %d deaths (esperaba 1)" % senal_d.size())
	_exige(int(_gs.get("kills")) == kills_d + 1, "T12 doble daño: dos rings en el mismo tick no registered una kill")
	_exige((gems.get("soltadas") as Array).size() == gems_d + 1, "T12 doble daño: dos rings en el mismo tick soltaron más de una gem")
	for i in 60:
		_sim_paso()

## (S4) Reproduction in the real scene: core stage with fixed seed — the
## minute-7 Corrupt Kernel boss must spawn and ACTIVATE for real (node inside
## the tree, active and visible, health > 0) and the HUD boss bar must show.
func _check_cementerio_s4_nucleo() -> void:
	_gs.call("set_state", 0)
	_gs.set("stage_solicitada", 4) # núcleo: main lo lee al arrancar
	var main = load("res://scenes/main.tscn").instantiate()
	main.set("run_seed", SEMILLA_FIJA)
	main.set("skip_menu", true)
	root.add_child(main)
	await process_frame
	await process_frame
	var player: Node = main.get_node_or_null("Jugador")
	var spawner: Node = main.get_node_or_null("Spawner")
	var panel: Node = main.get_node_or_null("PanelNivel")
	if player == null or spawner == null:
		fallos.append("cementerio S4 núcleo: main.tscn sin Jugador/Spawner")
		main.queue_free()
		_gs.set("stage_solicitada", -1)
		_gs.call("set_state", 0)
		await process_frame
		return
	player.set("invulnerable", true)
	var bosses: Array = []
	if spawner.has_signal("boss_spawn"):
		spawner.connect("boss_spawn", func(n: Node) -> void: bosses.append(n))
	Engine.time_scale = TIME_SCALE_PRUEBA
	var t0 := Time.get_ticks_msec()
	while float(_gs.get("time")) < 7.5 * 60.0 and bosses.is_empty():
		if (Time.get_ticks_msec() - t0) / 1000.0 > LIMITE_PARED_S:
			fallos.append("cementerio S4 núcleo: no se llegó al minuto 7.5 en %.0f s reales" % LIMITE_PARED_S)
			break
		if panel != null and bool(panel.call("is_open")):
			panel.call("aceptar_primera_para_prueba")
		await process_frame
	Engine.time_scale = 1.0
	_exige(not bosses.is_empty(), \
			"S4: el boss Kernel Corrupto no spawnó (minuto 7 de núcleo, seed fija)")
	if not bosses.is_empty():
		var boss: Node = bosses[0]
		_exige(boss.is_inside_tree(), "S4: el boss no está dentro del árbol de la escena")
		_exige(boss.is_visible_in_tree() and boss.is_processing(), \
				"S4: el boss no está active/visible (visible=%s, procesando=%s)" \
				% [str(boss.is_visible_in_tree()), str(boss.is_processing())])
		_exige(float(boss.get("health")) > 0.0, "S4: el boss has health <= 0")
		_exige(float(boss.get("max_health")) > 0.0, "S4: el boss has max_health <= 0")
		# HUD boss bar (main.gd wires boss_spawn to the HUD).
		var hud: Node = main.get_node_or_null("HUD")
		var row: Node = hud.get_node_or_null("%BossRow") if hud != null else null
		_exige(row != null and row.is_visible_in_tree(), \
				"S4: la bar de boss del HUD no se mostró")
		var bar: ProgressBar = hud.get_node_or_null("%BossBar") if hud != null else null
		_exige(bar != null and bar.is_visible_in_tree() and bar.value > 0.0, \
				"S4: la bar de boss del HUD no refleja health (%.1f)" \
				% (bar.value if bar != null else -1.0))
	main.queue_free()
	_gs.set("stage_solicitada", -1)
	_gs.call("set_state", 0)
	await process_frame
