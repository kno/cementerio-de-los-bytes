extends SceneTree
## Comprobación headless de la Fase 1 (esqueleto T1 + jugabilidad T2).
## Uso: godot --headless --path . -s tools/check_project.gd
## 1) Comprobaciones estáticas (recursos, escenas, scripts, audio, texts).
## 2) Simulación acelerada de una run completa: spawner, disparos, kills,
##    pool acotado y scan al 100 %.
## 3) T12: integridad de la death (señal + kill + gem por fuente de daño)
##    y simulaciones deterministas de paso fijo (independent del pacing).
## Termina con código 1 si falta algo (RED) y 0 si todo está (GREEN).

## Ajustes de la simulación.
const TIME_SCALE_PRUEBA := 90.0 # el time de juego avanza 90x el real
const LIMITE_PARED_S := 600.0 # tope de time real de la simulación
## Paso fijo de la simulación determinista (T12/S2-S3): el motor va congelado
## (Engine.time_scale = 0 + árbol pausado) y el arnés conduce cada sistema a
## mano con este delta constante (orden de árbol: física y luego proceso). Así
## el desarrollo de la run (level, arsenal, kills) no depende del pacing
## real (FPS headless) y es reproducible con la misma seed.
const PASO_FIJO := 1.0 / 60.0
## Pasos de simulación por frame real (el panel de level se atiende entre
## frames; cuanto más grande, menos frames y menos sobrecarga del motor).
const PASOS_POR_FRAME := 600
## Semilla fija de la run simulada: GameState siembra los RNG del world
## (grupo "world") desde ella, así el desarrollo de la run (y el orden de
## las mejoras del panel) es determinista entre ejecuciones. El juego real
## sigue usando seed aleatoria por run (main.gd: seed_run = -1).
## Valor cambiado en T5 (12345 → 54321): con el roll diverso (S3), la
## secuencia determinista de "aceptar siempre la primera opción" de 12345 no
## llega a offerir ningún passive en 7 subidas (sesgo estructural: al inicio
## hay 2 categorías de weapon frente a 1 de passive). 54321 da una secuencia
## variada (weapon_level, weapon, weapon_level, passive, passive_level, ...) que
## ejercita obtención y mejora de passives.
const SEMILLA_FIJA := 54321

var fallos: Array[String] = []
var _gs: Node # GameState, accedido dinámicamente (con -s no hay identificador global).

func _initialize() -> void:
	# Esperar un frame: los autoloads reciben _ready() cuando el árbol arranca.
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
	# Orientación vertical portrait (decisión del usuario, bugfix orientacion S2/S3).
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
		# UI Kit v2 (SENTINEL.EXE, T1/S1): hex exactos con significado fijo.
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
		# UI Kit v2 (T1/S2): las dos fuentes del kit presentes y aplicadas.
		_exige(FileAccess.file_exists("res://assets/fonts/PressStart2P-Regular.ttf"), "falta assets/fonts/PressStart2P-Regular.ttf")
		_exige(FileAccess.file_exists("res://assets/fonts/IBMPlexMono-Regular.ttf"), "falta assets/fonts/IBMPlexMono-Regular.ttf")
		_exige(FileAccess.file_exists("res://assets/fonts/OFL-PressStart2P.txt"), "falta licencia OFL de Press Start 2P")
		_exige(FileAccess.file_exists("res://assets/fonts/OFL-IBMPlexMono.txt"), "falta licencia OFL de IBM Plex Mono")
		_exige(t.get_font("font", "Title") != null, "theme: sin fuente de titulares (variacion Title)")
		# Botones primario/secundario (T1/S3) con tamaño táctil >= 44 px.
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

# --- UI Kit v2 (T1, S1-S3): paleta/theme/fuentes aplicados sin hex sueltos ----

## Hex de la paleta vieja que no debe quedar suelto en scripts/ui ni escenas UI
## (fuera de resources/palette.gd y los generadores de tools/).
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
	# Números de daño (S1): crítico=#FF4D5E, normal=#E6EEFF, curación=#7CFF5B.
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

# --- UI Kit v2 (T2, S4-S6): título, HUD y panel de level -----------------------

## Claves nuevas del kit v2 (T2): existen y resuelven en es y en (sin clave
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

## S4: cabeceras, ventana de consola con efecto de escritura, buttons táctiles
## (JUGAR primario), SALIR con motivo visible en web y línea RÉCORD/KILLS/N.MÁX.
func _check_t2_titulo() -> void:
	var path := "res://scenes/ui/menu.tscn"
	if not ResourceLoader.exists(path):
		fallos.append("S4: falta " + path)
		return
	_gs.call("set_state", 0)
	var menu: CanvasLayer = load(path).instantiate()
	root.add_child(menu)
	await process_frame
	var cabecera: Label = menu.get_node_or_null("%Header")
	_exige(cabecera != null and str(cabecera.text) == tr("TITLE_HEADER"), \
			"S4: el título no muestra la cabecera '%s' (%s)" % [tr("TITLE_HEADER"), \
					str(cabecera.text) if cabecera != null else "sin node %Header"])
	var copyright_lbl: Label = menu.get_node_or_null("%Copyright")
	_exige(copyright_lbl != null and str(copyright_lbl.text) == tr("TITLE_COPYRIGHT"), \
			"S4: falta la línea '(C) 1994 BYTEWORKS · ANTIVIRUS'")
	# Ventana de consola con efecto de escritura: al instante de instanciar el
	# text es un prefijo INCOMPLETO; completar_consola() lo termina ya.
	var consola: Label = menu.get_node_or_null("%ConsoleText")
	_exige(consola != null, "S4: falta la ventana de consola (%ConsoleText)")
	if consola != null:
		var completo := _t2_consola_completa()
		_exige(completo.begins_with(str(consola.text)) and consola.text.length() < completo.length(), \
				"S4: la consola no has efecto de escritura (text instantáneo: %d de %d)" \
				% [consola.text.length(), completo.length()])
		menu.call("completar_consola")
		_exige(str(consola.text) == completo, \
				"S4: completar_consola() no muestra las 4 líneas MEM CHK/MONTAR/PROCESOS/INFECTIÓN")
	# Botones: JUGAR primario y los tres con táctil >= 44 px.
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
	# SALIR en web: deshabilitado con motivo visible; fuera de web, active.
	var motivo: Label = menu.get_node_or_null("%QuitReason")
	if OS.has_feature("web"):
		_exige(salir != null and salir.disabled and motivo != null and motivo.visible, \
				"S4: en web SALIR debe estar deshabilitado con motivo visible")
	else:
		_exige(salir != null and not salir.disabled, "S4: SALIR no debería estar deshabilitado fuera de web")
	# Línea RÉCORD / KILLS / N.MÁX (data de SaveManager).
	var record: Label = menu.get_node_or_null("%Record")
	_exige(record != null and str(record.text).contains(tr("MENU_RECORD")) \
			and str(record.text).contains(tr("RECORD_KILLS")) \
			and str(record.text).contains(tr("MENU_NMAX")), \
			"S4: falta la línea RÉCORD/KILLS/N.MÁX (%s)" % (str(record.text) if record != null else "sin node %Record"))
	menu.queue_free()
	await process_frame

## Las 4 líneas de la consola del título, unidas (mismo orden que menu.gd).
func _t2_consola_completa() -> String:
	var lineas: Array[String] = [tr("TITLE_CONSOLA_MEM"), tr("TITLE_CONSOLA_MONTAR"), \
			tr("TITLE_CONSOLA_PROCESOS"), tr("TITLE_CONSOLA_INFECTION")]
	# La consola pinta los 4 mensajes en 2 líneas emparejadas (menú compacto
	# T14/T16); el check verifica los 4 mensajes, no su disposición en líneas.
	return "\n".join([lineas[0] + " · " + lineas[1], lineas[2] + " · " + lineas[3]])

## S5: rows TIME/KILLS/SCAN/DEF, HEALTH x/y y XP N.x e INFECTIÓN % con
## bars segmentadas del kit, y ranuras de weapon/passive con level y name.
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
	# Barras segmentadas del kit (12 px segmento / 3 px hueco).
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
	# El HUD solo se ve con run en curso (el arsenal se autoequipa con el
	# player), así que las ranuras se comprueban sobre una run real más
	# abajo; aquí solo las rows existen.
	var weapons_row: HBoxContainer = hud.get_node_or_null("%WeaponsRow")
	_exige(weapons_row != null and hud.get_node_or_null("%PassivesRow") != null, \
			"S5: el HUD no has las rows de weapons/passives")
	hud.queue_free()
	await process_frame
	# Con run real: la ranura de weapon lleva name y level (Ping.exe N.1).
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

## Texto de all los Labels del subárbol (comprobaciones de ranuras).
func _t2_text_arbol(n: Node) -> String:
	var out := ""
	if n is Label:
		out += (n as Label).text + " "
	for h in n.get_children():
		out += _t2_text_arbol(h)
	return out

## S6: cabecera 'SUBIDA DE LEVEL · N.x → N.y', ELIGE UNA MEJORA, TU BUILD,
## cards con arrow (N.2 → N.3 / NUEVO), footer TOCA UNA MEJORA, buttons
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
	# Nivel alto: +50 XP al skip NO provoca otra subida (la prueba mide el
	# +50 exacto, no el encadenado de subidas).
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
	# Tarjetas: cada una lleva arrow de level (N.x → N.y) o NUEVO.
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
	# La escena principal debe ser la run (main.tscn), no el boot.
	_exige(ResourceLoader.exists("res://scenes/main.tscn"), "falta scenes/main.tscn")
	_exige(str(ProjectSettings.get_setting("application/run/main_scene")) == "res://scenes/main.tscn",
			"run/main_scene no es res://scenes/main.tscn")
	# Escenas modulares.
	for r in ["scenes/player.tscn", "scenes/worm.tscn", "scenes/hud.tscn", "scenes/ping_projectile.tscn"]:
		_exige(ResourceLoader.exists("res://" + r), "falta " + r)
	# Scripts de los sistemas de T2.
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
	# Datos del weapon Ping.exe (WeaponData .tres).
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
	# Armas (base + evoluciones) como .tres con WeaponData y levels de dato.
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
	# Pasivos como .tres con PassiveData.
	for r in PASIVOS_FASE2:
		var path := "res://resources/passives/%s.tres" % r
		var pd = null
		if ResourceLoader.exists(path):
			pd = load(path)
		_exige(pd != null, "falta " + path)
		if pd != null:
			_exige(pd.get("id") != null and str(pd.get("id")) != "", path + " sin id")
			_exige(int(pd.get("max_level")) >= 2, path + " sin max_level")
	# Scripts y escenas del gameplay de Fase 2.
	for r in [
		"scripts/weapons/arsenal.gd", "scripts/weapons/weapon_stats.gd",
		"scripts/weapons/wave_effect.gd", "scripts/fx/spark.gd",
		"scripts/passives/passive_data.gd", "scripts/systems/roll.gd",
		"scripts/ui/level_up_panel.gd", "scenes/level_up_panel.tscn",
		"scenes/wave_effect.tscn", "scenes/spark.tscn",
	]:
		_exige(FileAccess.file_exists("res://" + r), "falta " + r)
	# GameState guarda seed y quarantine (roll determinista por run).
	if _gs != null:
		_exige(_gs.get("seed") != null, "GameState sin seed")
		_exige(_gs.get("quarantine") != null, "GameState sin quarantine")
	# Roll determinista: misma seed -> mismas options; quarantine respetada.
	_check_roll()
	# Sfx de disparo por weapon nueva.
	for n in ["disparo_firewall", "disparo_emp", "disparo_scan", "disparo_drone", "disparo_sudo"]:
		_exige(_hay_audio("sfx", n + "_1"), "falta sfx " + n + "_1")
	# Sprites provisionales: iconos de weapons/passives y projectiles nuevos.
	for r in _paths_sprites_fase2():
		_exige(FileAccess.file_exists("res://assets/" + r), "falta assets/" + r)
	# Textos nuevos es/en.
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
	# Cuarentena: la opción excluida no vuelve a salir.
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

# --- T5 (S1/S4): descripciones en los Resources --------------------------------

## Cada WeaponData/PassiveData lleva clave de descripción y genera text no
## vacío en es y en, con números reales del recurso y sin claves sin resolver.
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

# --- T5 (S3): variedad de categorías en el roll --------------------------------

## Con arsenal mixto (>=3 categorías disponibles) las 3 options salen de
## categorías distintas (varias seeds). Con arsenal casi completo solo
## quedan categorías de mejora y la quarantine se respeta.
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
	# (b2) Arsenal casi completo: 6 weapons equipadas (5 subibles, 1 al máximo)
	# y 6 passives al máximo → sin huecos nuevos; solo categoría weapon_level.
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

## (a) El rectángulo del panel con 3 options debe caber dentro del viewport
## vertical y estar centrado horizontalmente. (b) Subidas de level encadenadas
## (>=5 seguidas) aceptando siempre la primera opción: level final >= 6, el
## juego se reanuda tras cada cierre y GameState.panel_level vuelve a false.
func _check_panel_level() -> void:
	print("-- Panel de level: encaje en viewport 180x320 + encadenado --")
	# El headless arranca con una ventana cuadrada; se fuerza el override de
	# ventana del proyecto (540x960, múltiplo entero x3) para que el rect
	# visible coincida con el viewport base 180x320 como en la ejecución real.
	root.size = Vector2i(540, 960)
	await process_frame
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	# Aislamiento (T8): el panel es una prueba de UI/flujo; una run nueva
	# garantiza level/XP/infección limpios (sin residuos de comprobaciones
	# anteriores, p. ej. la infección residual que recortaría la XP exacta del
	# primer gain_xp) y seed fija para el roll.
	_gs.call("new_run", SEMILLA_FIJA)
	# Mundo congelado (time_scale 0): la prueba es de UI/flujo, no de
	# gameplay; así ninguna kill suelta da XP y altera el encadenado.
	Engine.time_scale = 0.0
	var panel: Node = main.get_node_or_null("PanelNivel")
	_exige(panel != null, "main.tscn sin node PanelNivel")
	if panel == null:
		main.queue_free()
		return
	var vp: Vector2 = root.get_visible_rect().size
	_exige(vp == Vector2(180, 320), "visible rect != 180x320 (es %s)" % vp)
	# (a) Abrir el panel con 3 options y medir su rectángulo.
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
	# (c) T5/S2: regenerate cards (Reintentar) deja el container solo con
	# las options actuales: las viejas se retiran YA (no quedan huérfanas).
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
	# (b) Encadenado: 5 subidas de level seguidas aceptando la primera opción.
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

# --- Simulación determinista de paso fijo (T12, S2/S3) ---------------------------

## El motor va congelado durante la simulación determinista: time_scale 0
## (delta 0 en all partes) + pausa (el motor no llama a
## _process/_physics_process en los nodes pausables; GameState, que es ALWAYS,
## recibe delta 0 y no avanza el time). El arnés conduce los sistemas a mano
## en orden de árbol (física y luego proceso), sólo en los nodes que el motor
## procesaría (bandera de proceso: los nodes libres del pool quedan fuera).
var _sim_meall := {} # Script -> {"_process": bool, "_physics_process": bool}
var _sim_cand_fisica: Array[Node] = []
var _sim_cand_proceso: Array[Node] = []

func _sim_congelar() -> void:
	Engine.time_scale = 0.0
	paused = true

func _sim_descongelar() -> void:
	Engine.time_scale = 1.0
	paused = false

## Recalcula la lista de nodes cuyo script define _process/_physics_process
## (una vez por frame; la bandera de proceso se filtra por paso, así los nodes
## del pool pedidos/devueltos a mitad de frame también son correctos).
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

## Un paso fijo: física (Jugador antes que su hijo Arsenal, orden de árbol)
## y proceso, con delta constante PASO_FIJO. Equivale a un frame del juego
## real a 60 Hz (un tick de física + un pase de proceso por paso).
func _sim_paso() -> void:
	for n in _sim_cand_fisica:
		if n.is_physics_processing():
			n.call("_physics_process", PASO_FIJO)
	for n in _sim_cand_proceso:
		if n.is_processing():
			n.call("_process", PASO_FIJO)

# --- Fase 1, T2: simulación acelerada de una run --------------------------

## Simulación determinista de paso fijo (T12/S2-S3): el motor va congelado y
## el arnés conduce cada sistema a mano con PASO_FIJO (orden de árbol). El
## desarrollo de la run (level, arsenal, kills) ya no depende del pacing
## real (FPS headless) y es reproducible con SEMILLA_FIJA. Las aserciones son
## las mismas que antes; sólo se retira la medición de FPS (dependía del
## pacing real y no es una aserción).
func _simular_run() -> void:
	print("-- Simulación de run (paso fijo determinista %.0f Hz, seed %d) --" % [1.0 / PASO_FIJO, SEMILLA_FIJA])
	var main = load("res://scenes/main.tscn").instantiate()
	# Partida determinista: seed fija (el world se siembra desde ella) y
	# arranque directo (skip_menu: el flujo de menús se comprueba aparte).
	main.set("run_seed", SEMILLA_FIJA)
	main.set("skip_menu", true)
	# El motor se congela INMEDIATAMENTE (choose_stage reanuda el árbol en
	# set_state, por eso se vuelve a congelar tras el add_child): cualquier
	# frame del motor antes del paso fijo movería a los enemies y avanzaría
	# el time con el delta real (pacing) y rompería la reproducibilidad.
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
	# Gancho de prueba: el player sobrevive para poder medir scan y kills.
	player.set("invulnerable", true)
	var panel = main.get_node_or_null("PanelNivel")
	var proj_pool: Node = main.get_node_or_null("Proyectiles")
	var total_proy := 0
	var max_proj_active := 0
	if proj_pool != null:
		total_proy = int(proj_pool.get("total"))
	var aceptadas := 0
	# El primer frame del motor tras congelar entrega a los nodes ALWAYS
	# (GameState) un delta residual del pacing real (el frame pesado del
	# add_child): time/infección quedan contaminados con un valor no
	# determinista. new_run los dejó a 0 y sólo ese frame los tocó:
	# se re-zero para que el paso fijo arranque desde un estado reproducible.
	_gs.set("time", 0.0)
	_gs.set("infection", 0.0)
	# Paso fijo manual (el motor ya va congelado desde el add_child).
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
			# Prueba: aceptar siempre la primera opción de mejora.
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
		# El pool está pre-instanciado: nunca debe crecer más allá de su máximo.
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
	# Fase 2: la subida de level automática debe dejar weapons y passives equipados.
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

## El Gusano es anterior a T6: su escena sigue en scenes/ (la usa main.tscn).
func _path_escena_enemy(type: String) -> String:
	if type == "worm":
		return "res://scenes/worm.tscn"
	return "res://scenes/enemies/%s.tscn" % type

## Estáticos: scripts, escenas, sprites, sfx y texts de T6.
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
	# La arena de pruebas es sólo de desarrollo: main.tscn no debe referenciarla.
	var main_txt := FileAccess.get_file_as_string("res://scenes/main.tscn")
	_exige(not main_txt.contains("test_arena"), "main.tscn referencia test_arena (sólo desarrollo)")
	# Sprites: walk y death con >= 4 frames por enemy, y frames propios del boss (S9).
	for e in TODOS_ENEMIGOS_FASE3 + ["kernel_corrupt"]:
		for anim in ["walk", "death"]:
			for i in 4:
				var path := "res://assets/sprites/%s_%s_%d.png" % [e, anim, i]
				_exige(FileAccess.file_exists(path), "falta " + path)
	_exige(FileAccess.file_exists("res://assets/sprites/boss_projectile.png"), "falta assets/sprites/boss_projectile.png")
	# Sfx placeholder nuevos (S9).
	for n in ["aparicion_popup", "explota_popup", "explosion_trojan", "roar_boss", "boss_shot", "crypto_bonus"]:
		_exige(_hay_audio("sfx", n + "_1"), "falta sfx " + n + "_1")
	# Nombres con clave tr() es/en (S9).
	var claves := ["ENEMY_WORM", "ENEMY_TROJAN", "ENEMY_POPUP", "ENEMY_SPAM", \
			"ENEMY_BUG", "ENEMY_RANSOMWARE", "BOSS_KERNEL_CORRUPT"]
	TranslationServer.set_locale("es")
	for c in claves:
		_exige(tr(c) != c and tr(c) != "", "falta traducción es de " + c)
	TranslationServer.set_locale("en")
	for c in claves:
		_exige(tr(c) != c and tr(c) != "", "falta traducción en de " + c)
	TranslationServer.set_locale("es")
	# Estadísticas base por enemy (constante ESTADISTICAS): perfiles distintos.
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

## API común de EnemyBase y comportamiento de los 6 enemies (worm incluido).
func _check_fase3_api() -> void:
	var base = null
	if FileAccess.file_exists("res://scripts/enemies/enemy_base.gd"):
		base = load("res://scripts/enemies/enemy_base.gd")
	_exige(base != null, "no se pudo cargar enemy_base.gd")
	var mult_elite := 8.0
	if base != null:
		mult_elite = float(base.get_script_constant_map().get("ELITE_HEALTH_MULT", 8.0))
	# Todos los enemies heredan directamente de EnemyBase.
	for e in TODOS_ENEMIGOS_FASE3:
		var s = null
		if FileAccess.file_exists("res://scripts/enemies/%s.gd" % e):
			s = load("res://scripts/enemies/%s.gd" % e)
		_exige(s != null and s.get_base_script() == base, "%s.gd no hereda directamente de EnemyBase" % e)
	# La API común se comprueba sobre una instancia (has_method/has_signal no
	# resuelven los métodos del script desde el recurso Script).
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
	# La run debe estar en curso para que los enemies se procesen.
	_gs.call("new_run", -1)
	var grid = load("res://scripts/systems/spatial_grid.gd").new()
	root.add_child(grid)
	var objetivo := Node2D.new()
	objetivo.global_position = Vector2(90.0, 160.0)
	root.add_child(objetivo)
	# Stub de player (grupo "player") para la explosión del Popup.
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
	# Limfooterza: ningún node de prueba sobrevive a la comprobación.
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
	# Animaciones con >= 4 frames (walk y death).
	var sprite: AnimatedSprite2D = n.get("_sprite")
	_exige(sprite != null and sprite.sprite_frames != null, "%s sin Sprite/SpriteFrames" % type)
	if sprite != null and sprite.sprite_frames != null:
		_exige(sprite.sprite_frames.get_frame_count("walk") >= 4, "%s: walk con < 4 frames" % type)
		_exige(sprite.sprite_frames.get_frame_count("death") >= 4, "%s: death con < 4 frames" % type)
	# Reset (API común de pool) y register en la rejilla espacial.
	var stats := {
		"health": 100.0, "speed": 40.0, "dano_contacto": 10.0,
		"grid": grid, "player": objetivo, "pool": pool,
	}
	n.call("reset", Vector2(40.0, 40.0), stats)
	_exige(not bool(n.call("esta_muerto")), "%s: esta_muerto() == true tras reset" % type)
	_exige(float(n.get("health")) > 0.0, "%s: health <= 0 tras reset" % type)
	var cerca: Array = grid.consultar_circulo(n.global_position, 6.0)
	_exige(cerca.has(n), "%s: no registrado en la rejilla tras reset" % type)
	# Comportamientos específicos (con el node aún vivo).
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
	# Daño letal generoso: el ransomware de élite parte con health x8.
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
	# Popup: al morir explota en daño pequeño en área (player cercano).
	if type == "popup":
		_exige(float(stub.get("dano_recibido")) - antes_dano >= 8.0, \
				"popup: la explosión no dañó al player cercano (daño %.1f)" % (float(stub.get("dano_recibido")) - antes_dano))
	# Flags de élite (minibosses de T7): health x8, escala 1.5, restaurables.
	# Ransomware es élite por defecto: en él, apply_elite es idempotente.
	var n2: Node2D = pool.request()
	if n2 != null:
		n2.call("reset", Vector2(60.0, 40.0), stats.duplicate())
		var health_before := float(n2.get("health"))
		if type == "ransomware":
			# Élite por defecto: health x8 ya en el reset; apply_elite es idempotente.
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
			# Reset sin élite restaura el estado normal (flags y escala).
			n2.call("reset", Vector2(60.0, 40.0), stats.duplicate())
			_exige(not bool(n2.get("es_elite")) and n2.scale == Vector2.ONE \
					and is_equal_approx(float(n2.get("health")), 100.0), \
					"%s: reset no restauró el estado no élite" % type)
		grid.call("remove", n2) # sin referencias colgantes en la rejilla
	# Ransomware: señal de bonus (crypto-bits/cofre para T7) al morir.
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

## Popup: aparece/desaparece cíclicamente (visible + en rejilla / fantasma +
## fuera de rejilla). Legibilidad (bugfix playtest2 S2): la fase oculta nunca
## es invisible — es un fantasma semitransparente (alfa <= 0.5).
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

## Bug: zigzag errático — el camino recorrido debe ser más largo que la recta.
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

## Jefe Kernel Corrupto: health/señales para la bar (T7), fases por % de health,
## projectiles pooled (el pool no crece) y death con secuencia.
func _check_fase3_boss() -> void:
	if not ResourceLoader.exists("res://scenes/enemies/kernel_corrupt.tscn"):
		return # ya reportado como falta
	var escena = load("res://scenes/enemies/kernel_corrupt.tscn")
	var boss: Node2D = escena.instantiate()
	root.add_child(boss)
	await process_frame
	# Campos y señales para la bar de boss (los provee T7).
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
	# Pool propio de projectiles (sin instantiate en caliente).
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
	# Fases por % de health: daño simulado -> cambio de fase con señal.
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
	# Ataques en fase 3: los projectiles salen del pool interno y el pool no crece.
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
	# Muerte con secuencia: señal boss_muerto y estado muerto.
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

# --- Fase 3, T7: StageData, spawner por tabla, flujo y results (S6/S7/S8) --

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

## (S6) Los 5 .tres de stage: StageData válido, tramos que cubren la duración,
## roster sólo con types existentes y boss Kernel Corrupto en núcleo.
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
		# Tramos: no vacíos, crecientes, con roster/densidad/intervalo válidos.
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
		# Cobertura de la duración: el primer tramo starts en 0 y el último
		# arranca antes de que termine la stage.
		_exige(int(tramos[0].get("minuto_desde", -1)) == 0, "%s: el primer tramo no starts en el minuto 0" % path)
		_exige(float(tramos[tramos.size() - 1].get("minuto_desde", 0.0)) * 60.0 < dur, \
				"%s: los tramos no cubren la duración (%.0f s)" % [path, dur])
		# Jefe: sólo el núcleo (Kernel Corrupto al final).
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
		# Validación propia del recurso.
		if sd.has_method("validate"):
			var problemas: Array = sd.call("validate")
			_exige(problemas.is_empty(), "%s: validate() reportó %s" % [path, JSON.stringify(problemas)])
		else:
			_exige(false, path + ": StageData sin validate()")
	# Nombres de stage con clave tr() resuelta en es y en.
	for name in claves_names:
		TranslationServer.set_locale("es")
		_exige(tr(name) != name and tr(name) != "", "falta traducción es de " + name)
		TranslationServer.set_locale("en")
		_exige(tr(name) != name and tr(name) != "", "falta traducción en de " + name)
	TranslationServer.set_locale("es")

## (S7) El spawner respeta la tabla: seed fija, tramo por minuto, roster con
## pesos, miniboss programado y densidad mínima; el pool cubre los 6 types y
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
	# (a) Primer minuto de placa_base: sólo worms (roster del tramo 0).
	for i in range(int(60.0 / delta)):
		_gs.set("time", float(i) * delta)
		spawner.call("_process", delta)
	var vistos := {}
	for t in spawner.call("types_spawnidos"):
		vistos[str(t)] = true
	_exige(not vistos.is_empty(), "el spawner no spawnió nada en el primer minuto")
	for t in vistos:
		_exige(t == "worm", "el tramo 0 de placa_base spawnió %s (esperaba sólo worm)" % t)
	# (b) Miniboss programado: ransomware élite en el minuto 4.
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
	# (c) Resto de la stage: densidad mínima, roster completo y sin types ajenos.
	# (El ransomware del miniboss también es esperado: no está en ningún roster.)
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
	# (d) Jefe programado: núcleo, Kernel Corrupto en el minuto 7.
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
	# Limfooterza del arnés.
	_gs.call("set_state", 0)
	for n in [spawner, pools, grid, player]:
		n.queue_free()
	await process_frame

## (S8) Flujo headless: menú → selección → run → results, instanciables
## y navegables por señal; main.tscn arranca con menú salvo gancho de pruebas.
func _check_flujo_ui() -> void:
	for r in ["scenes/ui/menu.tscn", "scenes/ui/stage_select.tscn", "scenes/ui/results.tscn",
			"scripts/ui/menu.gd", "scripts/ui/stage_select.gd", "scripts/ui/results.gd"]:
		_exige(ResourceLoader.exists("res://" + r), "falta " + r)
	if not ResourceLoader.exists("res://scenes/ui/menu.tscn"):
		return # ya reportado como falta
	# (a) Menú: señales + buttons (no se pulsa Salir: cerraría el proceso).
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
	# (b) Selección de stage: 5 cards, bloqueo progresivo por SaveManager.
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
		# Mejor result visible en la card.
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
	# (c) Results: estadísticas y buttons por señal.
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
		# Sin stage siguiente (última stage): el botón no debe quedar accionable.
		res.call("configurar", {"gano": true, "stage": 4, "time": 300.0, "kills": 50,
				"level": 7, "crypto": 200, "hay_siguiente": false})
		var bs: Button = res.get_node_or_null("%BotonSiguiente")
		_exige(bs != null and (not bs.visible or bs.disabled), \
				"sin stage siguiente, el botón Siguiente no debe quedar accionable")
		res.queue_free()
		await process_frame
	# (d) main.tscn como entrada: sin skip_menu muestra el menú y choose_stage
	# inicia la run con su StageData.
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
## result sobreviven a save/load en user:// (con restauración del estado).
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
	# Mejor result: conserva el mejor de cada stage.
	sm.get("data")["best_result"] = [[], [], [], [], []]
	sm.call("register_result", 0, {"kills": 10, "time_sec": 100.0, "level": 3, "victoria": true, "crypto": 5})
	sm.call("register_result", 0, {"kills": 5, "time_sec": 50.0, "level": 2, "victoria": false, "crypto": 1})
	var mejor: Array = sm.call("get_best_result", 0)
	_exige(mejor.size() >= 4 and int(mejor[0]) == 10, "mejor result: no conservó el mejor (%s)" % JSON.stringify(mejor))
	sm.call("register_result", 0, {"kills": 20, "time_sec": 90.0, "level": 4, "victoria": true, "crypto": 9})
	mejor = sm.call("get_best_result", 0)
	_exige(mejor.size() >= 4 and int(mejor[0]) == 20, "mejor result: no actualizó con uno mejor (%s)" % JSON.stringify(mejor))
	# Restauración del estado original.
	sm.set("data", snapshot)
	sm.call("save_data")

## (S8) La bar de boss del HUD refleja la health del boss (daño simulado) y el
## rótulo de élite aparece en los minibosses.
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
	# Rótulo de élite para minibosses (enemy normal con elite=true).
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
	# El boss muere -> señal boss_muerto y la bar se oculta.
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

## ¿El script de `path` declara el método `metodo`? (sin instanciar)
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

## Estáticos: scripts, artefacto basura borrado, tablas de events, sfx,
## sprites y texts de T8.
func _check_t8_estaticos() -> void:
	for r in RUTAS_EVENTOS_T8:
		_exige(FileAccess.file_exists(r), "falta " + r)
	_exige(FileAccess.file_exists("res://scripts/systems/items.gd"), "falta scripts/systems/items.gd")
	# Artefacto basura de T7 (name equivocado; ningún código lo carga).
	_exige(not FileAccess.file_exists("res://resources/stages/placa_corrupta.tres"),
			"resources/stages/placa_corrupta.tres no debe existir (artefacto de T7)")
	# Cada stage programa al menos un event y sólo con claves válidas.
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
	# API común de los events (level de script): iniciar(duracion).
	for r in RUTAS_EVENTOS_T8:
		_exige(_script_has_metodo(r, "iniciar"), r + " sin iniciar(duracion)")
	# Los pools exponen los enemies active (Pantallazo los congela).
	_exige(_script_has_metodo("res://scripts/systems/node_pool.gd", "nodes_in_use"),
			"NodePool sin nodes_in_use()")
	_exige(_script_has_metodo("res://scripts/systems/enemy_pools.gd", "enemies_active"),
			"EnemyPools sin enemies_active()")
	# El player se cura (item Backup).
	_exige(_script_has_metodo("res://scripts/player/player.gd", "curar"), "player.gd sin curar(cantidad)")
	# GameState: medidor de infección con reset por stage.
	_exige(_gs != null and _gs.get("infection") != null, "GameState sin campo infection")
	_exige(_script_has_metodo("res://scripts/autoload/game_state.gd", "add_infection"),
			"GameState sin add_infection(cantidad)")
	_exige(_script_has_metodo("res://scripts/autoload/game_state.gd", "reduce_infection"),
			"GameState sin reduce_infection(cantidad)")
	# main.tscn aloja el node de items.
	var main_txt := FileAccess.get_file_as_string("res://scenes/main.tscn")
	_exige(main_txt.contains("Objetos"), "main.tscn sin node Objetos")
	# Sfx placeholder nuevos (T8).
	for n in ["event_notice", "backup", "defrag", "formatear", "infection"]:
		_exige(_hay_audio("sfx", n + "_1"), "falta sfx " + n + "_1")
		_exige(_hay_audio("sfx", n + "_2"), "falta sfx " + n + "_2")
	# Sprites de los items y icono de infección.
	for r in ["sprites/item_backup.png", "sprites/item_defrag.png", "sprites/item_formatear.png"]:
		_exige(FileAccess.file_exists("res://assets/" + r), "falta assets/" + r)
	_exige(FileAccess.file_exists("res://assets/sprites/icon_infection.png"), "falta assets/sprites/icon_infection.png")
	# Textos es/en (notices de event, items e infección).
	var claves := ["EVENTO_PANTALLAZO_AZUL", "EVENTO_LLUVIA_POPUPS", "EVENTO_SOBRECARGA", \
			"OBJETO_BACKUP", "OBJETO_DEFRAG", "OBJETO_FORMATEAR", "HUD_INFECTION"]
	TranslationServer.set_locale("es")
	for c in claves:
		_exige(tr(c) != c and tr(c) != "", "falta traducción es de " + c)
	TranslationServer.set_locale("en")
	for c in claves:
		_exige(tr(c) != c and tr(c) != "", "falta traducción en de " + c)
	TranslationServer.set_locale("es")

## (S3) API común de los events de forma aislada: iniciar(fin), active y
## señal finalizado (una sola vez al expirar).
func _check_events_api() -> void:
	for clave in EVENTOS_T8:
		var path := "res://scripts/events/%s.gd" % clave
		if not FileAccess.file_exists(path):
			continue # ya reportado como falta
		var e = load(path).new()
		# Sin add al árbol: la cuenta atrás se conduce a mano para que el
		# motor no se mezcle con la comprobación.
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

## (S3) Integración: el spawner dispara los events de la tabla de la stage
## activa (seed fija), con notice, efecto reversible (Pantallazo congela y
## reduce spawns) y oleadas de Lluvia/Overload.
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
	# Etapa de prueba: roster sólo worms (todo lo demás viene de events),
	# densidad kill y los 3 events programados en el tramo 0.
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
	# Observación del congelamiento (Pantallazo) y de su reversibilidad.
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
				# El congelamiento dura 2 s: se comprueba 3.5 s después de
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
	# El roster de la stage sólo spawnéa worms: popup/bug/spam sólo pueden
	# venir de Lluvia de popups y Overload.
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

## (S4) Objetos en el suelo: aparecen por time, se recogen al tocar y
## aplican su efecto (cura 30 %, daño en área, daño+aturdimiento en radius).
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
	# (a) Backup: cura 30 % de la health máxima y kill la infección.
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
	# (b) Formatear: daño en área alrededor del player (radius 55).
	var enemy := _spawn_enemy_prueba(grid, player, player.global_position + Vector2(40.0, 0.0))
	objs.call("spawn_item", "formatear", player.global_position)
	await process_frame
	await process_frame
	_exige(enemy != null and is_instance_valid(enemy) and float(enemy.get("health")) < 70.0, \
			"Formatear no dañó al enemy cercano (health %.1f)" % (float(enemy.get("health")) if enemy != null and is_instance_valid(enemy) else -1.0))
	# (c) Defrag: daño+aturdimiento en radius grande (90) y kill la infección.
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
	# (d) Spawn por time: cerca del umbral 60-90 s aparece un item.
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

## Enemigo de prueba para los items: Gusano con speed 0 (no se mueve).
func _spawn_enemy_prueba(grid: Node, player: Node2D, pos: Vector2) -> Node2D:
	if not ResourceLoader.exists("res://scenes/worm.tscn"):
		return null
	var e: Node2D = load("res://scenes/worm.tscn").instantiate()
	root.add_child(e)
	e.call("reset", pos, {"health": 100.0, "speed": 0.0, "dano_contacto": 0.0,
			"grid": grid, "player": player})
	return e

## (S5) Nivel de infección: sube con el time, penaliza spawn y XP, sube con
## la death de élites, se resetea por stage y se ve en el HUD.
func _check_infection_t8() -> void:
	print("-- T8: Nivel de infección (S5) --")
	if _gs == null:
		return
	if _gs.get("infection") == null or not (_gs.has_method("add_infection") and _gs.has_method("reduce_infection")):
		return # ya reportado como falta por las comprobaciones estáticas
	# (a) Reset por stage y subida con el time de stage.
	_gs.call("new_run", 1)
	_exige(is_equal_approx(float(_gs.get("infection")), 0.0), "la infección no arrancó en 0")
	var antes := float(_gs.get("infection"))
	_gs.call("_process", 10.0) # 10 s de stage sin frames intermedios
	var despues := float(_gs.get("infection"))
	_exige(despues > antes, "la infección no sube con el time de stage (%.3f -> %.3f)" % [antes, despues])
	# (b) Sumar/reduce con tope 0..100.
	_gs.call("new_run", 1)
	_gs.call("add_infection", 200.0)
	_exige(is_equal_approx(float(_gs.get("infection")), 100.0), "add_infection no topa en 100")
	_gs.call("reduce_infection", 500.0)
	_exige(is_equal_approx(float(_gs.get("infection")), 0.0), "reduce_infection no toca suelo en 0")
	# (c) La penalización proporcional elegida es de ritmo de spawn (hasta
	# +50 % a infección 100; ver game_state.gd): se comprueba con la misma
	# seed en (d). No hay penalización de XP (la regla elegida está
	# documentada en FASES.md/README).
	# (d) Penalización de spawn: misma seed, infección 100 spawnéa más.
	await _check_penalizacion_spawn_infection()
	# (e) La death de un élite sube la infección.
	await _check_infection_elite()
	# (f) HUD: bar con icono que refleja el medidor y notice de event.
	await _check_hud_infection()

## (S5/d) Misma seed y stage: con infección 100 el spawner produce más
## kills spawns en 30 s que con infección 0 (intervalo reducido hasta -33 %).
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

## (S5/e) Morir un élite sube la infección (la corrupción se libera al morir).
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

## (S5/f) El HUD muestra la infección (bar propia con icono) y el notice de
## event como subtítulo accesible; el medidor se resetea por stage.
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
	# UI Kit v2 (T2, S5): bar segmentada; 42 % con 5 segmentos = 2 llenos.
	_exige(int(bar.get("segmentos_llenos")) == 2, \
			"la bar de infección no refleja GameState.infection (%d segmentos)" \
			% int(bar.get("segmentos_llenos")))
	var icono: TextureRect = hud.get_node_or_null("%InfectionIcon")
	_exige(icono != null and icono.texture != null, "la bar de infección no has icono")
	# Notice de event (subtítulo accesible reusa la label Notice del HUD).
	if hud.has_method("show_event_notice"):
		hud.call("show_event_notice", "pantallazo_azul")
		await process_frame
		var notice: Label = hud.get_node_or_null("%Notice")
		_exige(notice != null and notice.visible and str(notice.text) == tr("EVENTO_PANTALLAZO_AZUL"), \
				"el notice de event no se mostró (%s)" % (str(notice.text) if notice != null else "sin node"))
	# Reset por stage.
	_gs.call("new_run", 9)
	_exige(is_equal_approx(float(_gs.get("infection")), 0.0), "la infección no se resetea al empezar stage")
	await process_frame
	_exige(int(bar.get("segmentos_llenos")) == 0, "la bar de infección no se reseteó (%d segmentos)" \
			% int(bar.get("segmentos_llenos")))
	hud.queue_free()
	await process_frame

## (S10) Rendimiento headless: con los 6 types + boss la población llega a
## 300+ activas, los sub-pools por type no crecen y se mide el FPS observado.
## La densidad se fuerza con una StageData de prueba (densidad_min 300).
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
	# Totales de cada sub-pool al inicio: no deben crecer durante la prueba.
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

## (S10) Simulación de stage completa con boss: núcleo (Kernel Corrupto al
## minuto 7) hasta el fin (victoria por boss muerto o scan 100 %).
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

# --- Bugfix táctil web (T9, S1-S3): grupo del joystick + entrada en navegador --

## (S1/S2) El node Joystick de main.tscn pertenece al grupo "touch_joystick"
## (player.gd lo busca por ese grupo) y, con Platform.has_touch() active y
## GameState.jugando(), un InputEventScreenTouch/ScreenDrag produce dirección
## analógica en el joystick y movimiento del player en la dirección esperada.
## (S3) El gate jugando() manhas el joystick inerte en PAUSA (panel de
## level) y Platform.has_touch() no revienta en headless.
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
	# tope de max_niveles
	sm.call("add_crypto_bits", 100000)
	var guard := 0
	while int(sm.call("get_shop_level", "vida")) < up.max_niveles and guard < 10:
		bool(sm.call("buy_upgrade", up))
		guard += 1
	_exige(int(sm.call("get_shop_level", "vida")) == up.max_niveles, "no se alcanzó max_niveles")
	_exige(not bool(sm.call("buy_upgrade", up)), "compra sobre el tope debió fallar")
	# sin fondos
	var sm2: Node = sm
	sm2.call("add_crypto_bits", -1000000)
	_exige(not bool(sm2.call("buy_upgrade", load("res://resources/shop/dano.tres"))), "compra sin fondos debió fallar")
	# persistencia: el JSON guardado lleva shop_levels
	var f := FileAccess.open("user://save.json", FileAccess.READ)
	_exige(f != null, "save.json ausente tras comprar")
	if f:
		var parsed = JSON.parse_string(f.get_as_text())
		_exige(parsed is Dictionary and parsed.has("shop_levels") 				and int((parsed as Dictionary)["shop_levels"].get("vida", 0)) == up.max_niveles, \
				"shop_levels no persistido en save.json")
	# aplicación al arrancar la run: player con vida comprada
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
	# restaurar estado de pruebas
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
	# stats aplicados al arrancar: honeypot vida_mult 1.3 -> 130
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
	# persistencia en save.json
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
	# restaurar estado de pruebas
	(sm.get("data") as Dictionary)["achievements"] = []
	sm.call("save_data")

func _check_tactil_web() -> void:
	print("-- Bugfix táctil web (T9, S1-S3): grupo + entrada del joystick --")
	# (0) Platform.has_touch() no revienta en headless y devuelve bool.
	var plat: Node = root.get_node_or_null("Platform")
	_exige(plat != null, "autoload Platform no accesible")
	if plat != null:
		var ht = plat.call("has_touch")
		_exige(typeof(ht) == TYPE_BOOL, "Platform.has_touch() no devuelve bool")
		# Simular un navegador con pantalla táctil: forzar la detección
		# cacheada (en headless no hay JavaScriptBridge ni touchscreen).
		if "_touch_cache" in plat:
			plat.set("_touch_cache", true)
			plat.set("_cache_listo", true)
	# Partida real con el node Joystick de main.tscn.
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
	# (a) El node pertenece al grupo que player.gd:92 busca.
	_exige(joystick.is_in_group("touch_joystick"), \
			"el node Joystick no pertenece al grupo touch_joystick (player.gd no recibe la dirección)")
	player.set("invulnerable", true)
	# (b) Toque + arrastre to arriba con la run en curso.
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
	# 150 px to arriba: el delta se satura al radius del stick cualquiera
	# sea la escala de events (ventana 540x960 -> viewport 180x320).
	arrastre.position = Vector2(90.0, 10.0)
	Input.parse_input_event(arrastre)
	await process_frame
	var dir_js: Vector2 = joystick.get("direccion")
	_exige(dir_js.length() > 0.5, "el joystick no registró la dirección del arrastre (%s)" % dir_js)
	_exige(dir_js.y < -0.5, "la dirección del joystick no es to arriba (%s)" % dir_js)
	# El player termina moviéndose en la dirección esperada (to arriba).
	for i in 30:
		await process_frame
	_exige(player.global_position.y < pos_antes.y - 10.0, \
			"el player no se movió to arriba con el joystick (y %.1f -> %.1f)" % [pos_antes.y, player.global_position.y])
	# Soltar el toque resetea la dirección.
	var suelta := InputEventScreenTouch.new()
	suelta.index = 0
	suelta.pressed = false
	suelta.position = Vector2(90.0, 130.0)
	Input.parse_input_event(suelta)
	await process_frame
	_exige(joystick.get("direccion") == Vector2.ZERO, \
			"soltar el toque no reseteó la dirección del joystick (%s)" % joystick.get("direccion"))
	# (c) Gate jugando(): en PAUSA (panel de level abierto) el joystick es
	# inerte aunque reciba el toque directamente.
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

# --- Bugfix joystick desplazado en web móvil (T12): las posiciones de event
# --- (espacio de ventana) deben convertirse al espacio del canvas donde dibuja
# --- _draw(). Con stretch canvas_items + escala entera + centrado, ventana ≠
# --- viewport y sin la conversión la base del joystick flotante aparece
# --- desplazada del dedo tocado (el error crece con la distancia al origin).

## (a) Unitario de la matemática con transformaciones sintéticas: la escala
## headless es 1 (identidad), así que el desplazamiento no es reproducible
## headless directamente; la transformación sintética (escala 3, con y sin
## offset) ejerce la conversión ventana -> canvas que aplica el fix.
## (b) Integración (path táctil, vía _input real con parse_input_event): el
## origin y el stick del stick deben ser la posición ENTREGADA por el pipeline
## pasada por la transformación viva del viewport (ct_inv). Arnés: en headless
## la cola de Input pre-convierte las posiciones inyectadas por la escala
## entera ventana/viewport (540x960 -> /3) antes de entregarlas a _input, y la
## ct del canvas puede cambiar entre frames (artefacto headless observado:
## offset y ~0.32 px, no determinista); por eso un oyente captura, por
## event, la posición entregada JUNTO con la ct de ese instante, y la
## expectativa se calcula con ellas (el _input del oyente y el del joystick
## corren de forma sincrónica en el mismo frame, con la misma ct). Con la escala viva del
## canvas = 1 esta parte es guarda de regresión del cableado; la
## discriminación de la conversión la llevan el unitario (a) y la inspección
## de código (d).
## (c) Integración (path ratón-web): igual con _input_ratón directo (la
## llamada directa no pasa por el pipeline: la posición entregada es la
## enviada), con la ct releída al inicio de la región síncrona;
## Platform.is_web() no es falseable en headless.
## (d) Inspección de código: las tres paths (táctil abajo, arrastre y ratón
## web) deben pasar por el helper _pos_en_canvas.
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
	# (a) Matemática sintética del helper estático (ver unidad abajo). El guard
	# evita un error de llamada seca (mata la coroutine y da un falso CHECK
	# OK); has_method cubre métodos estáticos (comprobado en 4.8).
	if s.has_method("ventana_a_canvas"):
		_check_ventana_a_canvas_unitario(s)
	else:
		_exige(false, \
				"T12a: touch_joystick.gd sin ventana_a_canvas(pos, transform) (helper estático testeable)")
	# (d) Inspección de código: cada path debe convertir su posición con el
	# helper (en headless la escala del canvas es 1 y no hay otra forma de
	# exigir el cableado de las tres paths).
	var fuente := FileAccess.get_file_as_string(path_script)
	for trecho in ["_pos_en_canvas(toque.position)", "_pos_en_canvas(arrastre.position)", \
			"_pos_en_canvas(button.position)", "_pos_en_canvas(m.position)"]:
		_exige(fuente.contains(str(trecho)), \
				"T12d: touch_joystick.gd sin %s (las tres paths deben pasar por el helper _pos_en_canvas)" % str(trecho))
	# (b) Integración táctil por la path real (_input vía parse_input_event).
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
	# Oyente de posiciones entregadas: el pipeline headless pre-convierte las
	# posiciones inyectadas (escala entera ventana/viewport) antes de _input,
	# y la ct del canvas puede cambiar entre frames (artefacto headless no
	# determinista): se captura posición + ct por event.
	var oyente := Node.new()
	var oyente_script := GDScript.new()
	oyente_script.source_code = "extends Node\nvar capturas: Array = []\nfunc _input(event: InputEvent) -> void:\n\tif event is InputEventScreenTouch:\n\t\tcapturas.append([(event as InputEventScreenTouch).position, get_viewport().get_canvas_transform()])\n\telif event is InputEventScreenDrag:\n\t\tcapturas.append([(event as InputEventScreenDrag).position, get_viewport().get_canvas_transform()])\n"
	oyente_script.reload()
	oyente.set_script(oyente_script)
	root.add_child(oyente)
	# Toque abajo + arrastre: origin y stick deben ser la posición entregada
	# pasada por el helper (ct_inv), con el delta saturado al radius.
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
	# (c) Ruta ratón-web: _input_ratón directo (is_web no es falseable aquí y
	# la llamada directa no pasa por el pipeline de entrada). Región síncrona:
	# la ct releída aquí es la que verá el script en cada llamada.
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

## (a) Unitario de la conversión con transformaciones sintéticas: la escala
## headless es 1 (identidad) y el desplazamiento no es reproducible headless
## directamente; escala 3 sin offset y con offset ejercitan la matemática
## ventana -> canvas que aplica el fix (ventana 540x960 -> viewport 180x320:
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
	# Identidad (headless/escritorio sin stretch): la posición pasa intacta.
	var r_id = s.call("ventana_a_canvas", Vector2(123, 456), Transform2D())
	_exige(r_id is Vector2 and (r_id as Vector2) == Vector2(123, 456), \
			"T12a: ventana_a_canvas con identidad alteró la posición (%s)" % str(r_id))
	# Ida y vuelta: transformación * ventana_a_canvas(p) == p (sin deriva).
	var r_rt = s.call("ventana_a_canvas", Vector2(333, 777), t_x3_off)
	var rt: Vector2 = t_x3_off * (r_rt as Vector2) if r_rt is Vector2 else Vector2.ZERO
	_exige(r_rt is Vector2 and rt.is_equal_approx(Vector2(333, 777)), \
			"T12a: ida y vuelta ventana->canvas->ventana no cierra (%s)" % str(rt))

# --- Bugfix cementerio de los bytes (T10, S1-S4): dirección fantasma tras el
# --- panel de level, origin del rayo Scan_Beam, background infinito y bosses reales.

func _check_cementerio() -> void:
	print("-- Bugfix cementerio (T10): S1 dirección, S2 rayo, S3 background, S4 bosses --")
	await _check_cementerio_s1()
	await _check_cementerio_s2()
	await _check_cementerio_s3()
	await _check_cementerio_s4_placa()
	await _check_cementerio_s4_nucleo()

## (S1) Al close el panel de level la dirección del joystick debe quedar
## reseteada: el soltado del toque/ratón ocurrido durante la pausa no llega al
## joystick (node pausable), así que la última dirección quedaba pegada y el
## player seguía avanzando al reanudar. Se abre el panel con el toque aún
## mantenido (sin enviar soltado, como en el bug real) y se exige: dirección
## cero y player quieto sin toque nuevo.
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
	# Toque + arrastre to arriba: el joystick registra dirección y el
	# player starts a moverse (el toque queda MANTENIDO a propósito).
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
	# El panel de level se abre con el toque aún mantenido; el soltado durante
	# la pausa no se envía (es justo el event que se perdía en el bug).
	_gs.call("gain_xp", int(_gs.call("xp_necesaria")))
	await process_frame
	_exige(bool(panel.call("is_open")), "S1: el panel no se abrió al raise de level")
	panel.call("aceptar_primera_para_prueba")
	await process_frame
	_exige(bool(_gs.call("jugando")), "S1: el juego no se reanudó tras aceptar la mejora")
	# (a) La dirección del joystick debe quedar a cero (antes del fix pegaba).
	_exige(joystick.get("direccion") == Vector2.ZERO, \
			"S1: la dirección del joystick persiste tras close el panel (%s)" % str(joystick.get("direccion")))
	# (b) Sin toque nuevo, el player no debe moverse.
	var pos_cierre: Vector2 = player.global_position
	await _cementerio_frames(panel, 30)
	var deriva: float = pos_cierre.distance_to(player.global_position)
	_exige(deriva < 0.5, \
			"S1: el player sigue avanzando tras close el panel (deriva %.1f px)" % deriva)
	_gs.call("set_state", 0)
	main.queue_free()
	await process_frame

## (S2) El origin del rayo Scan_Beam debe seguir al player mientras el rayo
## está active (antes se fijaba a la posición del disparo). Fuego determinista
## sin ticks del árbol entre pasos: enemy a 40 px, disparo manual, mover al
## player 120 px y check que el origin se actualizó.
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
	# Enemigo dentro del rango del rayo (rango 140): worm a 40 px.
	var enemy: Node2D = spawner.call("_spawnear", "worm", false, \
			player.global_position + Vector2(40.0, 0.0))
	_exige(enemy != null, "S2: no se pudo spawnear el enemy de prueba")
	# Fuego determinista: cooldown a 0 y un tick manual (sin ticks del árbol).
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
	# Mover al player 120 px y avanzar otro tick con el rayo aún active.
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

## (S3) El TileMap de background debe seguir al player: tras moverlo 2000 px (y un
## segundo movimiento), el área pintada debe seguir cubriéndolo y el node debe
## quedar cuantizado a la rejilla de tiles. Antes del fix el TileMap era
## finito y fuera del área pintada se jugaba sin background.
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
	# (a) Mover al player 2000 px a la derecha: el background debe seguirlo.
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

## Espera n frames aceptando mejoras si el panel de level se abre (la prueba
## no debe depender del ritmo de subidas de la run).
func _cementerio_frames(panel: Node, n: int) -> void:
	for i in n:
		if panel != null and bool(panel.call("is_open")):
			panel.call("aceptar_primera_para_prueba")
		await process_frame

## true si la celda del player cae dentro del rango de celdas pintadas.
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

## (S4) Reproducción en la escena real: stage placa_base con seed fija — el
## miniboss ransomware del minuto 4 debe spawnar y ACTIVARSE de verdad (node
## dentro del árbol, active y visible, health > 0, élite) y la bar de boss del
## HUD debe showse (no solo la lógica del spawner aislado).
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
		# Barra de miniboss del HUD (main.gd cablea miniboss_spawn al HUD).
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

## (Bugfix pantalla de inicio web) El node HUD (CanvasLayer de main.tscn) nunca
## se ocultaba: en MENÚ, selección de stage y results sus bars (health, XP,
## scan, infección, kills, row de boss) se dibujaban encima de los texts
## del menú (reporte del usuario: "los texts se superponen"). El HUD solo debe
## ser visible durante la run (JUGANDO y PAUSA: con el panel de level
## abierto el juego está pausado, pero el HUD sigue visible debajo del panel).
## Tras instanciar main.tscn en MENÚ: el HUD y su row de health/scan NO son
## visibles; al iniciar la run (JUGANDO) son visibles; al volver al menú
## (volver_al_menu) o al terminar (finalizar -> FIN) se ocultan de nuevo.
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
	# UI Kit v2 (T2, S5): el scan ya no has bar (es %% en text); la
	# segunda bar de referencia es la de infección (segmentada).
	var bar_seg: Control = hud.get_node_or_null("%InfectionBar")
	_exige(health_bar != null and bar_seg != null, "HUD sin %HealthBar/%InfectionBar")
	# (a) MENÚ: el HUD y su row de health no deben ser visibles (sus
	# bars se dibujaban encima de los texts del menú: el bug reportado).
	_exige(not hud.visible, "en MENÚ el HUD sigue visible (sus bars se dibujan sobre el menú)")
	_exige(not health_bar.is_visible_in_tree(), "en MENÚ la row de health del HUD es visible")
	_exige(not bar_seg.is_visible_in_tree(), "en MENÚ la bar de infección del HUD es visible")
	# (b) JUGANDO: el HUD y sus bars deben ser visibles.
	main.call("choose_stage", 0)
	await process_frame
	_exige(bool(_gs.call("jugando")), "choose_stage(0) no inició la run")
	_exige(hud.visible, "en JUGANDO el HUD no es visible")
	_exige(health_bar.is_visible_in_tree() and bar_seg.is_visible_in_tree(), \
			"en JUGANDO las bars de health/infección no son visibles")
	# (c) Volver al menú desde la run: el HUD debe ocularse de nuevo.
	_gs.call("volver_al_menu")
	await process_frame
	_exige(not hud.visible, "volver_al_menu no ocultó el HUD")
	# (d) Fin de run (estado FIN): el HUD también debe hidese.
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

# --- Bugfix cementerio-bugfix-playtest2 (T11, S1-S3): claves crudas en las
# --- pantallas de menú y enemies que "desaparecen" en la stage Nube.

const SEMILLA_NUBE := 31415 # seed fija de la simulación diagnóstica de Nube
## Muertes emitidas por la señal death durante la simulación S2 (las acumula
## _cementerio2_on_death; al terminar se compara con GameState.kills).
var _s2_deaths_total := 0
## instance_id de los enemies que emitieron death durante la simulación S2
## (se consume al volver el node al pool, para exigir una death por salida).
var _s2_muertos := {}

func _check_cementerio2() -> void:
	print("-- Bugfix playtest2 (T11): S1 text crudo en menús, S2 desapariciones en Nube --")
	await _check_cementerio2_s1()
	await _check_cementerio2_s2()

## (S1) El usuario reportó "arregla la pantalla de inicio": el menú y el boot
## mostraban las CLAVES CRUDAS (GAME_TITLE, MENU_PLAY, ...) porque Godot no
## auto-traduce el text de las escenas. Ningún Label/Button de las escenas UI
## debe quedar con un text igual a una clave de translations.csv, y el menú
## debe show el título traducido.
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
			# Spot-check del reporte literal del usuario: el título del menú
			# debe ser el text traducido, no la clave.
			var title: Label = node.get_node_or_null("%Title")
			_exige(title != null and title.text != "" and title.text != "GAME_TITLE" \
					and title.text == tr("GAME_TITLE"), \
					"S1: el menú no muestra el título traducido (%s)" \
					% (str(title.text) if title != null else "sin node %Title"))
		node.queue_free()
		await process_frame

## Claves de translations.csv (primera column; las claves son tokens simples,
## los campos entrecomillados con comas no afectan al corte por coma).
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

## Recursivo: ningún Label/Button/RichTextLabel con text igual a una clave.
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

## (S2) El usuario reportó "estoy en el level 3 y los enemies desaparecen sin
## haberlos matado". La stage 3 (Nube) has un roster dominado por Popup, cuyo
## cycle visible/hidden (1.4 s / 0.9 s) es por diseño. Diagnóstico con evidencia:
## simulación de Nube con seed fija rastreando la población por type y todo
## node que desaparezca SIN emitir death (devuelto al pool, liberado, hidden o
## fuera de rejilla). Se exige:
##   (a) ningún enemy vuelva al pool sin haber emitido death (descarta
##       devoluciones erróneas por densidad/distancia/events y reciclado);
##   (b) ningún enemy no-popup quede fuera de rejilla ni invisible;
##   (c) el cycle del Popup se observe alternando (es la desaparición reportada);
##   (d) legibilidad: un Popup hidden es un FANTASMA semitransparente (nunca
##       invisible) y cada death emite su señal (deaths == GameState.kills).
## T12/S1: el rastreo se PRE-CONECTA a all las instancias de los sub-pools
## antes de la simulación (el cableado perezoso en la primera observación
## perdía emisiones de deaths anteriores a la primera muestra del node) y la
## simulación es de paso fijo determinista (T12/S3, sin pacing real).
func _check_cementerio2_s2() -> void:
	_gs.call("set_state", 0)
	_gs.set("stage_solicitada", 2) # stage 3 de la campaña: Nube
	var main = load("res://scenes/main.tscn").instantiate()
	main.set("run_seed", SEMILLA_NUBE)
	main.set("skip_menu", true)
	# El motor se congela INMEDIATAMENTE (choose_stage reanuda el árbol en
	# set_state): cualquier frame del motor antes del paso fijo movería a los
	# enemies y avanzaría el time con el delta real (pacing) y rompería la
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
	# --- Arnés de rastreo ---------------------------------------------------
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
	# PRE-CONEXIÓN (T12/S1): la señal death se cablea a TODAS las instancias
	# de los sub-pools ANTES de la simulación. El rastreo perezoso anterior
	# (conectar en la primera observación del node) perdía emisiones de
	# enemies que morían antes de su primera muestra (spawn + death en el
	# mismo frame): "deaths con señal != kills" y devoluciones al pool
	# flageladas sin death injustamente.
	for type_pre in pools.call("types"):
		var sub_pre: Node = pools.get_node_or_null("Pool_" + str(type_pre))
		if sub_pre == null:
			continue
		var nodes_pre: Array = (sub_pre.get("_libres") as Array).duplicate()
		nodes_pre.append_array(sub_pre.call("nodes_in_use"))
		for e_pre in nodes_pre:
			e_pre.connect("death", _cementerio2_on_death.bind(e_pre))
	# Simulación determinista (T12/S3): el motor ya va congelado desde el
	# add_child; los pasos se conducen a mano con PASO_FIJO y el muestreo de
	# uso se toma por lote. El primer frame del motor tras congelar entrega a
	# GameState (ALWAYS) un delta residual del pacing real: se re-zero
	# time/infección (new_run los dejó a 0) para que el paso fijo
	# arranque desde un estado reproducible.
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
		# Población por type (máximo observado).
		var t_juego: float = float(_gs.get("time"))
		if int(t_juego) != ultimo_seg:
			ultimo_seg = int(t_juego)
			for type_p in pop:
				pop_max[type_p] = maxi(int(pop_max.get(type_p, 0)), int(pop[type_p]))
		# Salidas del uso: ¿hubo una death que las explique?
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
	# El pool no cambia de tamaño y ningún node en uso fue liberado.
	var totales_ok := true
	for type in pools.call("types"):
		var sub: Node = pools.get_node_or_null("Pool_" + str(type))
		if sub != null and int(sub.get("total")) != int(totales_antes.get(str(type), -1)):
			totales_ok = false
	var invalidos := 0
	for id_fin in en_uso_antes:
		if not is_instance_valid(en_uso_antes[id_fin]["node"]):
			invalidos += 1
	# --- Reporte de evidencia -----------------------------------------------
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

## Cable de la señal death de la simulación S2: acumula el total de deaths y
## marca el node (toda devolución al pool debe tener una death que la explique).
func _cementerio2_on_death(_type: String, _pos: Vector2, _es_elite: bool, node: Node) -> void:
	_s2_deaths_total += 1
	_s2_muertos[node.get_instance_id()] = true

# --- T12 (S1): integridad de la death — TODA death pasa por morir() ----------

## Regla: toda death de enemy pasa por EnemyBase.morir() -> señal death ->
## GameState.register_kill() + gems (grupo "gems".soltar). La matriz mata
## cada uno de los 6 types por cada fuente de daño disponible contra enemies
## (los 5 modos de weapon + los 2 efectos de área de items) y exige: señal
## death exactamente una vez (con su type), +1 kill y +1 gem en la posición
## del enemy. La Chispa es FX puro (sin daño) y el contacto daña al player
## (no a enemies): ninguna daña enemies y no entra en la matriz. Además se
## comprueba la idempotencia del doble daño en el mismo frame (una death,
## una señal, una kill, una gem) y la ventana spawn + death en el mismo
## frame (la que el rastreo perezoso del check perdía).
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
	# El motor se congela INMEDIATAMENTE después de instanciar la escena:
	# choose_stage (en _ready) deja la stage de campaña activa y reanuda el
	# árbol (set_state JUGANDO), así que los frames de calentamiento spawnearían
	# enemies por densidad mínima y contaminarían el recuento de kills/gems
	# (y sus mas_cercano robarían objetivos a los enemies de prueba).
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
	# Etapa vacía: el spawner no interfiere (sólo existen los enemies de prueba).
	spawner.call("set_stage", load("res://scripts/systems/stage_data.gd").new())
	player.set("invulnerable", true)
	# Los pasos se conducen a mano con _sim_paso (el motor va congelado).
	_sim_recompute_nodes()
	# (0) Extremo a extremo con la gem real: un enemy a 100 px (fuera del imán de 42 px)
	# muere por rayo -> el node Gemas real gana exactamente una gem.
	var gems_before_real: int = (gems_real.get("_gems") as Array).size()
	_check_gem_real(arsenal, pools, grid, player, gems_real, gems_before_real)
	# La gem real sale del grupo "gems": su recogida por imán contaminaría el
	# recuento por fuente (el stub de abajo registra cada soltar).
	gems_real.remove_from_group("gems")
	var gems := Node2D.new()
	var stub := GDScript.new()
	stub.source_code = "extends Node2D\nvar soltadas: Array = []\nfunc soltar(pos: Vector2) -> void:\n\tsoltadas.append(pos)\n"
	stub.reload()
	gems.set_script(stub)
	gems.add_to_group("gems")
	root.add_child(gems)
	# (1) Matriz: 6 types × 8 fuentes de daño.
	for type in TODOS_ENEMIGOS_FASE3:
		for fuente in FUENTES_DANO_T12:
			_check_death_por_fuente(type, fuente, player, pools, grid, arsenal, items, gems)
	# (2) Doble daño en el mismo frame (idempotencia).
	_check_doble_dano(pools, grid, player, arsenal, gems)
	# Limfooterza.
	_sim_descongelar()
	gems.queue_free()
	gems_real.add_to_group("gems")
	main.queue_free()
	_gs.set("stage_solicitada", -1)
	_gs.call("set_state", 0)
	await process_frame

## Equipa sólo las weapons indicadas (al level máximo, sin cooldown): dispara en
## el primer tick de física del arsenal.
func _equip_weapons(arsenal: Node, paths: Array) -> void:
	var weapons := []
	for path in paths:
		var data = load(str(path))
		weapons.append({"data": data, "path": str(path), "level": data.max_level(), "cooldown": 0.0})
	arsenal.set("weapons", weapons)

## (0) Extremo a extremo con la gem real (node Gemas de main.tscn, grupo "gems").
## Fuente: RAYO (beam que apunta exacto, sin abanico de projectiles) y enemy
## a 100 px: dentro del rango del rayo (140+) y fuera del imán de gems (42 px)
## para que la gem soltada no sea recogida durante la comprobación.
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
	# La secuencia de death termina y el node vuelve al pool (sin fugas).
	for i in 60:
		_sim_paso()
	_exige(not (sub.call("nodes_in_use") as Array).has(e), \
			"T12: el worm de la gem real no volvió al pool")

## (1) Un type de enemy muerto por una fuente de daño: exige señal death
## una vez (con su type), +1 kill, +1 gem en la posición del enemy y el
## retorno del node al pool tras la secuencia de death.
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
	# Vida 8 (el ransomware élite parte con x8: 64): la matriz prueba el flujo
	# de death por fuente, no el balance (las stats reales las cubre
	# _check_enemy). Inmóvil (speed 0) para posición determinista.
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
	# El node vuelve al pool tras la secuencia de death (sin fugas).
	for i in 60:
		_sim_paso()
	_exige(not (sub.call("nodes_in_use") as Array).has(e), \
			"T12: %s: el node no volvió al pool" % name)

## (2) Doble daño en el mismo frame: el flujo de death es idempotente — una
## death, una señal, una kill y una gem, aunque el enemy reciba varios
## daños antes de que nadie lo observe (ventana del race del rastreo perezoso).
func _check_doble_dano(pools: Node, grid: Node, player: Node,
		arsenal: Node, gems: Node) -> void:
	var sub: Node = pools.get_node_or_null("Pool_worm")
	if sub == null:
		fallos.append("T12: sin sub-pool de worm para el doble daño")
		return
	# (a) Dos daños letales consecutivos sin ningún tick del motor en medio.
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
	# (b) morir() repetido tras la death: ninguna segunda señal.
	e.call("morir")
	_exige(senal_a.size() == 1, "T12 doble daño: morir() repetido emitió otra señal")
	for i in 60:
		_sim_paso()
	# (c) Spawn + death en el mismo frame: la ventana en que el rastreo
	# perezoso del check perdía señales (death antes de cualquier observe
	# del node). Señal, kill y gem se emiten sin un solo frame de por medio.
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
	# (d) Dos weapons de ring en el mismo tick de física: la primera mata y la
	# segunda encuentra al enemy fuera de la rejilla (no hay doble death).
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

## (S4) Reproducción en la escena real: stage núcleo con seed fija — el boss
## Kernel Corrupto del minuto 7 debe spawnar y ACTIVARSE de verdad (node dentro
## del árbol, active y visible, health > 0) y la bar de boss del HUD showse.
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
		# Barra de boss del HUD (main.gd cablea boss_spawn al HUD).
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
