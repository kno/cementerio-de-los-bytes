extends SceneTree
## Comprobación headless de la Fase 1 (esqueleto T1 + jugabilidad T2).
## Uso: godot --headless --path . -s tools/check_project.gd
## 1) Comprobaciones estáticas (recursos, escenas, scripts, audio, textos).
## 2) Simulación acelerada de una partida completa: spawner, disparos, bajas,
##    pool acotado y escaneo al 100 %.
## 3) T12: integridad de la muerte (señal + baja + gema por fuente de daño)
##    y simulaciones deterministas de paso fijo (independientes del pacing).
## Termina con código 1 si falta algo (RED) y 0 si todo está (GREEN).

## Ajustes de la simulación.
const TIME_SCALE_PRUEBA := 90.0 # el tiempo de juego avanza 90x el real
const LIMITE_PARED_S := 60.0 # tope de tiempo real de la simulación
## Paso fijo de la simulación determinista (T12/S2-S3): el motor va congelado
## (Engine.time_scale = 0 + árbol pausado) y el arnés conduce cada sistema a
## mano con este delta constante (orden de árbol: física y luego proceso). Así
## el desarrollo de la partida (nivel, arsenal, bajas) no depende del pacing
## real (FPS headless) y es reproducible con la misma semilla.
const PASO_FIJO := 1.0 / 60.0
## Pasos de simulación por frame real (el panel de nivel se atiende entre
## frames; cuanto más grande, menos frames y menos sobrecarga del motor).
const PASOS_POR_FRAME := 600
## Semilla fija de la partida simulada: GameState siembra los RNG del mundo
## (grupo "mundo") desde ella, así el desarrollo de la partida (y el orden de
## las mejoras del panel) es determinista entre ejecuciones. El juego real
## sigue usando semilla aleatoria por partida (main.gd: semilla_partida = -1).
## Valor cambiado en T5 (12345 → 54321): con el sorteo diverso (S3), la
## secuencia determinista de "aceptar siempre la primera opción" de 12345 no
## llega a offerir ningún pasivo en 7 subidas (sesgo estructural: al inicio
## hay 2 categorías de arma frente a 1 de pasivo). 54321 da una secuencia
## variada (arma_nivel, arma, arma_nivel, pasivo, pasivo_nivel, ...) que
## ejercita obtención y mejora de pasivos.
const SEMILLA_FIJA := 54321

var fallos: Array[String] = []
var _gs: Node # GameState, accedido dinámicamente (con -s no hay identificador global).

func _initialize() -> void:
	# Esperar un frame: los autoloads reciben _ready() cuando el árbol arranca.
	await process_frame
	_gs = root.get_node_or_null("GameState")
	_exige(_gs != null, "autoload GameState no accesible en la simulación")
	_comprobar_ajustes()
	_comprobar_autoloads()
	_comprobar_buses()
	_comprobar_paleta()
	_comprobar_theme()
	await _comprobar_uikit_v2()
	await _comprobar_uikit_t2()
	_comprobar_assets()
	_comprobar_audio()
	_comprobar_traducciones()
	_comprobar_docs()
	_comprobar_fase1_t2()
	_comprobar_fase2()
	_comprobar_descripciones()
	_comprobar_sorteo_variedad()
	await _comprobar_fase3_t6()
	await _comprobar_fase3_t7()
	if _gs != null and ResourceLoader.exists("res://scenes/main.tscn"):
		await _comprobar_panel_nivel()
		await _simular_partida()
	await _comprobar_fase3_t8()
	await _comprobar_tactil_web()
	await _comprobar_joystick_canvas()
	await _comprobar_cementerio()
	await _comprobar_cementerio2()
	await _comprobar_integridad_muerte()
	await _comprobar_hud_visibilidad()
	if fallos.is_empty():
		print("CHECK OK: Fases 1-3 completas (estático + partida simulada + T6 + T7 + T8 + táctil web + joystick canvas T12 + cementerio T10 + playtest2 T11 + HUD por estado + integridad de muerte T12 + UI Kit v2 T1/T2)")
		quit(0)
	else:
		for f in fallos:
			printerr("FALLO: ", f)
		printerr("CHECK FALLIDO: %d problemas" % fallos.size())
		quit(1)

func _exige(cond: bool, msg: String) -> void:
	if not cond:
		fallos.append(msg)

func _comprobar_ajustes() -> void:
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
	_exige(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter") == 0, "filtro de textura no es nearest")
	for a in ["move_left", "move_right", "move_up", "move_down", "pause"]:
		_exige(InputMap.has_action(a), "falta acción de input " + a)

func _comprobar_autoloads() -> void:
	for n in ["GameState", "SaveManager", "AudioManager", "UIManager", "Platform"]:
		_exige(ProjectSettings.has_setting("autoload/" + n), "falta autoload " + n)
		_exige(root.has_node(n), "autoload no instanciado: " + n)

func _comprobar_buses() -> void:
	for b in ["Master", "Música", "SFX", "UI"]:
		_exige(AudioServer.get_bus_index(b) != -1, "falta bus " + b)

func _comprobar_paleta() -> void:
	var p = load("res://resources/palette.tres")
	_exige(p != null, "falta resources/palette.tres")
	if p:
		_exige(p.colores().size() <= 16, "la paleta tiene más de 16 colores")
		# UI Kit v2 (SENTINEL.EXE, T1/S1): hex exactos con significado fijo.
		_exige(p.fondo == Color("070A12"), "paleta: fondo != #070A12")
		_exige(p.get("panel") == Color("0C1424"), "paleta: panel != #0C1424")
		_exige(p.get("linea") == Color("1E2B45"), "paleta: linea != #1E2B45")
		_exige(p.get("texto") == Color("E6EEFF"), "paleta: texto != #E6EEFF")
		_exige(p.cian == Color("3DE0FF"), "paleta: cian/sistema != #3DE0FF")
		_exige(p.verde == Color("7CFF5B"), "paleta: verde/vida != #7CFF5B")
		_exige(p.amarillo == Color("FFC933"), "paleta: amarillo/alerta != #FFC933")
		_exige(p.magenta == Color("FF3EC8"), "paleta: magenta/infeccion != #FF3EC8")
		_exige(p.get("critico") == Color("FF4D5E"), "paleta: critico != #FF4D5E")
		_exige(p.rojo == Color("FF4D5E"), "paleta: rojo != #FF4D5E")

func _comprobar_theme() -> void:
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
		_exige(t.get_font("font", "Titulo") != null, "theme: sin fuente de titulares (variacion Titulo)")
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

func _comprobar_assets() -> void:
	var lista := [
		"player_idle_%d", "player_run_%d", "player_hurt_%d", "gusano_walk_%d", "gusano_death_%d",
	]
	for base in lista:
		for i in 4:
			var ruta: String = "res://assets/sprites/" + (base % i) + ".png"
			_exige(FileAccess.file_exists(ruta), "falta " + ruta)
	for r in ["sprites/ping_proyectil.png", "sprites/byte_gema.png", "tilesets/placa_base.png",
			"ui/icono_vida.png", "ui/icono_xp.png", "ui/icono_bajas.png", "ui/icono_escaneo.png"]:
		_exige(FileAccess.file_exists("res://assets/" + r), "falta assets/" + r)
	for f in ["PressStart2P-Regular.ttf", "IBMPlexMono-Regular.ttf"]:
		_exige(FileAccess.file_exists("res://assets/fonts/" + f), "falta fuente " + f)

func _comprobar_audio() -> void:
	for n in ["disparo_ping", "impacto", "muerte", "byte", "level_up", "dano"]:
		_exige(_hay_audio("sfx", n + "_1"), "falta sfx " + n + "_1")
		_exige(_hay_audio("sfx", n + "_2"), "falta sfx " + n + "_2")
	for n in ["hover", "click", "confirm", "error"]:
		_exige(_hay_audio("ui", n + "_1"), "falta ui " + n + "_1")
	for n in ["capa_1", "capa_2", "capa_3", "menu"]:
		_exige(_hay_audio("music", n), "falta música " + n)

func _hay_audio(dir: String, nombre: String) -> bool:
	for ext in ["ogg", "wav"]:
		if FileAccess.file_exists("res://assets/audio/%s/%s.%s" % [dir, nombre, ext]):
			return true
	return false

func _comprobar_traducciones() -> void:
	_exige(ResourceLoader.exists("res://translations/translations.es.translation"), "falta traducción es compilada")
	_exige(ResourceLoader.exists("res://translations/translations.en.translation"), "falta traducción en compilada")
	_exige(TranslationServer.get_locale().begins_with("es"), "locale por defecto no es es")
	_exige(tr("MENU_PLAY") == "Jugar", "tr(MENU_PLAY) != Jugar en es")
	_exige(tr("RESULT_WIN") == "¡Escaneo completo!", "tr(RESULT_WIN) != mensaje de victoria en es")
	TranslationServer.set_locale("en")
	_exige(tr("MENU_PLAY") == "Play", "tr(MENU_PLAY) != Play en en")
	_exige(tr("RESULT_WIN") == "Scan complete", "tr(RESULT_WIN) != Scan complete en en")
	TranslationServer.set_locale("es")

func _comprobar_docs() -> void:
	for d in ["ASSETS.md", "AUDIO.md", "CREDITS.md"]:
		_exige(FileAccess.file_exists("res://" + d), "falta " + d)

# --- UI Kit v2 (T1, S1-S3): paleta/theme/fuentes aplicados sin hex sueltos ----

## Hex de la paleta vieja que no debe quedar suelto en scripts/ui ni escenas UI
## (fuera de resources/palette.gd y los generadores de tools/).
const HEX_VIEJOS: Array[String] = ["0B0F1A", "39FF14", "00E5FF", "FF2BD6", "FFD400", "FF3B30"]
const RUTAS_UI_AUDITADAS: Array[String] = [
	"res://scenes/hud.tscn", "res://scenes/level_up_panel.tscn",
]

func _comprobar_uikit_v2() -> void:
	print("-- UI Kit v2 (T1): consumidores sin hex sueltos + números de daño --")
	var archivos: Array[String] = []
	for d in ["res://scripts/ui/", "res://scenes/ui/"]:
		var dir := DirAccess.open(d)
		if dir == null:
			fallos.append("no se pudo abrir " + d)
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
			_exige(not txt.contains(h), "hex viejo #%s suelto en %s (usar resources/palette.gd)" % [h, r])
	# Barra segmentada reutilizable (S3): segmento 12 px, hueco 3 px.
	var bs_path := "res://scripts/ui/barra_segmentada.gd"
	_exige(ResourceLoader.exists(bs_path), "falta scripts/ui/barra_segmentada.gd")
	if ResourceLoader.exists(bs_path):
		var bs = load(bs_path)
		var mapa_bs: Dictionary = bs.get_script_constant_map()
		_exige(float(mapa_bs.get("ANCHO_SEGMENTO", 0.0)) == 12.0, "barra_segmentada: segmento != 12 px")
		_exige(float(mapa_bs.get("HUECO", 0.0)) == 3.0, "barra_segmentada: hueco != 3 px")
	# Números de daño (S1): crítico=#FF4D5E, normal=#E6EEFF, curación=#7CFF5B.
	var p = GameState.PALETTE
	if p.get("critico") == null or p.get("texto") == null:
		return # paleta aún sin las propiedades del kit; ya reportado
	var dn := CanvasLayer.new()
	dn.set_script(load("res://scripts/ui/damage_numbers.gd"))
	root.add_child(dn)
	var esperado := {"critico": p.critico, "normal": p.texto, "curacion": p.verde}
	for tipo in esperado:
		dn.call("mostrar", Vector2(10.0, 10.0), str(tipo), str(tipo))
	await process_frame
	var vistos := {}
	for l: Label in dn.get("_pool") + dn.get("_activos").map(func(a): return a.n):
		var t := str(l.text)
		if esperado.has(t):
			vistos[t] = l.get_theme_color("font_color")
	dn.queue_free()
	for tipo in esperado:
		_exige(vistos.has(tipo), "damage_numbers: no se encontró la etiqueta de tipo '%s'" % tipo)
		if vistos.has(tipo):
			_exige(vistos[tipo] == esperado[tipo], \
					"damage_numbers: color de '%s' es %s, se esperaba %s" % [tipo, vistos[tipo], esperado[tipo]])

# --- UI Kit v2 (T2, S4-S6): título, HUD y panel de nivel -----------------------

## Claves nuevas del kit v2 (T2): existen y resuelven en es y en (sin clave
## cruda como texto).
const CLAVES_UIKIT_T2: Array[String] = [
	"TITLE_HEADER", "TITLE_COPYRIGHT", "TITLE_CONSOLA_MEM", "TITLE_CONSOLA_MONTAR",
	"TITLE_CONSOLA_PROCESOS", "TITLE_CONSOLA_INFECCION", "MENU_SALIR_WEB",
	"MENU_RECORD", "RECORD_BAJAS", "MENU_NMAX", "HUD_TIEMPO", "HUD_DEF",
	"HUD_VACIO", "PANEL_NIVEL_TITULO", "PANEL_BUILD", "PANEL_PIE", "BTN_OMITIR_XP",
	"CARD_NUEVO",
]

func _comprobar_uikit_t2() -> void:
	print("-- UI Kit v2 (T2): S4 título · S5 HUD · S6 panel de nivel --")
	_comprobar_t2_traducciones()
	await _comprobar_t2_titulo()
	await _comprobar_t2_hud()
	await _comprobar_t2_panel()

func _comprobar_t2_traducciones() -> void:
	for loc in ["es", "en"]:
		TranslationServer.set_locale(loc)
		for k in CLAVES_UIKIT_T2:
			_exige(tr(k) != k and tr(k) != "", "falta traducción %s de %s" % [loc, k])
	TranslationServer.set_locale("es")

## S4: cabeceras, ventana de consola con efecto de escritura, botones táctiles
## (JUGAR primario), SALIR con motivo visible en web y línea RÉCORD/BAJAS/N.MÁX.
func _comprobar_t2_titulo() -> void:
	var ruta := "res://scenes/ui/menu.tscn"
	if not ResourceLoader.exists(ruta):
		fallos.append("S4: falta " + ruta)
		return
	_gs.call("set_state", 0)
	var menu: CanvasLayer = load(ruta).instantiate()
	root.add_child(menu)
	await process_frame
	var cabecera: Label = menu.get_node_or_null("%Cabecera")
	_exige(cabecera != null and str(cabecera.text) == tr("TITLE_HEADER"), \
			"S4: el título no muestra la cabecera '%s' (%s)" % [tr("TITLE_HEADER"), \
					str(cabecera.text) if cabecera != null else "sin nodo %Cabecera"])
	var copyright_lbl: Label = menu.get_node_or_null("%Copyright")
	_exige(copyright_lbl != null and str(copyright_lbl.text) == tr("TITLE_COPYRIGHT"), \
			"S4: falta la línea '(C) 1994 BYTEWORKS · ANTIVIRUS'")
	# Ventana de consola con efecto de escritura: al instante de instanciar el
	# texto es un prefijo INCOMPLETO; completar_consola() lo termina ya.
	var consola: Label = menu.get_node_or_null("%ConsolaTexto")
	_exige(consola != null, "S4: falta la ventana de consola (%ConsolaTexto)")
	if consola != null:
		var completo := _t2_consola_completa()
		_exige(completo.begins_with(str(consola.text)) and consola.text.length() < completo.length(), \
				"S4: la consola no tiene efecto de escritura (texto instantáneo: %d de %d)" \
				% [consola.text.length(), completo.length()])
		menu.call("completar_consola")
		_exige(str(consola.text) == completo, \
				"S4: completar_consola() no muestra las 4 líneas MEM CHK/MONTAR/PROCESOS/INFECCIÓN")
	# Botones: JUGAR primario y los tres con táctil >= 44 px.
	var jugar: Button = menu.get_node_or_null("%BotonJugar")
	var opciones: Button = menu.get_node_or_null("%BotonOpciones")
	var salir: Button = menu.get_node_or_null("%BotonSalir")
	_exige(jugar != null and jugar.theme_type_variation == &"BotonPrimario", \
			"S4: JUGAR no usa la variación BotonPrimario del theme")
	for b in [jugar, opciones, salir]:
		if b == null:
			continue
		_exige(b.get_combined_minimum_size().y >= 44.0, \
				"S4: botón '%s' con táctil %.0f px < 44" % [b.name, b.get_combined_minimum_size().y])
	# SALIR en web: deshabilitado con motivo visible; fuera de web, activo.
	var motivo: Label = menu.get_node_or_null("%MotivoSalir")
	if OS.has_feature("web"):
		_exige(salir != null and salir.disabled and motivo != null and motivo.visible, \
				"S4: en web SALIR debe estar deshabilitado con motivo visible")
	else:
		_exige(salir != null and not salir.disabled, "S4: SALIR no debería estar deshabilitado fuera de web")
	# Línea RÉCORD / BAJAS / N.MÁX (datos de SaveManager).
	var record: Label = menu.get_node_or_null("%Record")
	_exige(record != null and str(record.text).contains(tr("MENU_RECORD")) \
			and str(record.text).contains(tr("RECORD_BAJAS")) \
			and str(record.text).contains(tr("MENU_NMAX")), \
			"S4: falta la línea RÉCORD/BAJAS/N.MÁX (%s)" % (str(record.text) if record != null else "sin nodo %Record"))
	menu.queue_free()
	await process_frame

## Las 4 líneas de la consola del título, unidas (mismo orden que menu.gd).
func _t2_consola_completa() -> String:
	var lineas: Array[String] = [tr("TITLE_CONSOLA_MEM"), tr("TITLE_CONSOLA_MONTAR"), \
			tr("TITLE_CONSOLA_PROCESOS"), tr("TITLE_CONSOLA_INFECCION")]
	return "\n".join(lineas)

## S5: filas TIEMPO/BAJAS/ESCANEO/DEF, VIDA x/y y XP N.x e INFECCIÓN % con
## barras segmentadas del kit, y ranuras de arma/pasivo con nivel y nombre.
func _comprobar_t2_hud() -> void:
	_gs.call("nueva_partida", SEMILLA_FIJA)
	_gs.set("nivel", 4)
	_gs.set("xp", 2)
	_gs.set("tiempo", 272.0) # 04:32
	_gs.set("duracion_partida", 650.0) # 272/650 = 42 % de escaneo (mock S5)
	_gs.set("bajas", 128)
	_gs.set("infeccion", 42.0)
	var hud: CanvasLayer = load("res://scenes/hud.tscn").instantiate()
	root.add_child(hud)
	await process_frame
	await process_frame
	var etq_tiempo: Label = hud.get_node_or_null("%EtiquetaTiempo")
	_exige(etq_tiempo != null and str(etq_tiempo.text).begins_with(tr("HUD_TIEMPO")) \
			and str(etq_tiempo.text).contains("04:32"), \
			"S5: TIEMPO no muestra mm:ss (%s)" % (str(etq_tiempo.text) if etq_tiempo != null else "sin nodo"))
	var etq_bajas: Label = hud.get_node_or_null("%EtiquetaBajas")
	_exige(etq_bajas != null and str(etq_bajas.text).contains("0128"), \
			"S5: BAJAS no muestra 0128 (%s)" % (str(etq_bajas.text) if etq_bajas != null else "sin nodo"))
	var etq_escaneo: Label = hud.get_node_or_null("%EtiquetaEscaneo")
	_exige(etq_escaneo != null and str(etq_escaneo.text).contains("42%"), \
			"S5: ESCANEO no muestra el %% (%s)" % (str(etq_escaneo.text) if etq_escaneo != null else "sin nodo"))
	var etq_def: Label = hud.get_node_or_null("%EtiquetaDef")
	_exige(etq_def != null and str(etq_def.text) == tr("HUD_DEF"), \
			"S5: falta 'DEF: /SECTOR-7' (%s)" % (str(etq_def.text) if etq_def != null else "sin nodo"))
	# Barras segmentadas del kit (12 px segmento / 3 px hueco).
	var barras: Dictionary = {}
	for nombre in ["%BarraVida", "%BarraXP", "%BarraInfeccion"]:
		var b: Control = hud.get_node_or_null(nombre)
		_exige(b is BarraSegmentada, "S5: %s no es una barra segmentada del kit" % nombre)
		barras[nombre] = b
	var b_inf: Control = barras.get("%BarraInfeccion")
	if b_inf != null:
		_exige(int(b_inf.get("segmentos_llenos")) == 2, \
				"S5: INFECCIÓN 42%% no refleja la barra segmentada (%d segmentos de 5)" \
				% int(b_inf.get("segmentos_llenos")))
	var etq_xp: Label = hud.get_node_or_null("%EtiquetaXP")
	_exige(etq_xp != null and str(etq_xp.text).contains(tr("HUD_XP")) and str(etq_xp.text).contains("N.4"), \
			"S5: XP no muestra 'XP N.4' (%s)" % (str(etq_xp.text) if etq_xp != null else "sin nodo"))
	# El HUD solo se ve con partida en curso (el arsenal se autoequipa con el
	# jugador), así que las ranuras se comprueban sobre una partida real más
	# abajo; aquí solo las filas existen.
	var fila_armas: HBoxContainer = hud.get_node_or_null("%FilaArmas")
	_exige(fila_armas != null and hud.get_node_or_null("%FilaPasivos") != null, \
			"S5: el HUD no tiene las filas de armas/pasivos")
	hud.queue_free()
	await process_frame
	# Con partida real: la ranura de arma lleva nombre y nivel (Ping.exe N.1).
	_gs.call("set_state", 0)
	_gs.set("etapa_solicitada", -1)
	var main = load("res://scenes/main.tscn").instantiate()
	main.set("omitir_menu", true)
	root.add_child(main)
	await process_frame
	await process_frame
	var hud2: CanvasLayer = main.get_node_or_null("HUD")
	var fila2: HBoxContainer = hud2.get_node_or_null("%FilaArmas") if hud2 != null else null
	var txt := _t2_texto_arbol(fila2) if fila2 != null else ""
	_exige(txt.contains("N.1") and txt.contains("Ping"), \
			"S5: la ranura de arma no muestra nombre + nivel (Ping ... N.1): '%s'" % txt)
	var fila_pasivos: HBoxContainer = hud2.get_node_or_null("%FilaPasivos") if hud2 != null else null
	_exige(fila_pasivos != null and _t2_texto_arbol(fila_pasivos).contains(tr("HUD_VACIO")), \
			"S5: la fila de pasivos sin pasivos no muestra la ranura VACÍA")
	main.queue_free()
	_gs.set("etapa_solicitada", -1)
	_gs.call("set_state", 0)
	await process_frame

## Texto de todos los Labels del subárbol (comprobaciones de ranuras).
func _t2_texto_arbol(n: Node) -> String:
	var out := ""
	if n is Label:
		out += (n as Label).text + " "
	for h in n.get_children():
		out += _t2_texto_arbol(h)
	return out

## S6: cabecera 'SUBIDA DE NIVEL · N.x → N.y', ELIGE UNA MEJORA, TU BUILD,
## tarjetas con flecha (N.2 → N.3 / NUEVO), pie TOCA UNA MEJORA, botones
## REINTENTAR (n) táctiles y OMITIR · +50 XP otorgando +50 XP reales.
func _comprobar_t2_panel() -> void:
	_gs.call("set_state", 0)
	_gs.set("etapa_solicitada", -1)
	var main = load("res://scenes/main.tscn").instantiate()
	main.set("semilla_partida", SEMILLA_FIJA)
	main.set("omitir_menu", true)
	root.add_child(main)
	await process_frame
	await process_frame
	var panel: Node = main.get_node_or_null("PanelNivel")
	if panel == null:
		fallos.append("S6: main.tscn sin nodo PanelNivel")
		main.queue_free()
		_gs.call("set_state", 0)
		await process_frame
		return
	# Nivel alto: +50 XP al omitir NO provoca otra subida (la prueba mide el
	# +50 exacto, no el encadenado de subidas).
	_gs.set("nivel", 20)
	_gs.set("xp", 0)
	_gs.call("ganar_xp", int(_gs.call("xp_necesaria"))) # 20 -> 21, abre el panel
	await process_frame
	_exige(bool(panel.call("esta_abierto")), "S6: el panel no se abrió al subir de nivel")
	var titulo: String = str(panel.get("_titulo").text if panel.get("_titulo") != null else "")
	_exige(titulo == tr("PANEL_NIVEL_TITULO") % [20, 21], \
			"S6: cabecera '%s' != '%s'" % [titulo, tr("PANEL_NIVEL_TITULO") % [20, 21]])
	var subtitulo: String = str(panel.get("_subtitulo").text if panel.get("_subtitulo") != null else "")
	_exige(subtitulo == tr("PANEL_SUBTITLE"), "S6: falta 'ELIGE UNA MEJORA' (%s)" % subtitulo)
	var build: String = str(panel.get("_build").text if panel.get("_build") != null else "")
	_exige(build.contains(tr("PANEL_BUILD")) and build.contains("N.1"), \
			"S6: la línea TU BUILD no muestra el arsenal actual ('%s')" % build)
	var pie: String = str(panel.get("_pie").text if panel.get("_pie") != null else "")
	_exige(pie.contains(tr("PANEL_PIE")), "S6: falta el pie 'TOCA UNA MEJORA PARA INSTALARLA' (%s)" % pie)
	var br: Button = panel.get("_boton_reintentar")
	var bo: Button = panel.get("_boton_omitir")
	_exige(br != null and str(br.text).contains("("), \
			"S6: REINTENTAR no muestra el nº de reintentos ('%s')" % (str(br.text) if br != null else "sin botón"))
	_exige(bo != null and str(bo.text).contains("+50"), \
			"S6: OMITIR no anuncia el +50 XP ('%s')" % (str(bo.text) if bo != null else "sin botón"))
	for b in [br, bo]:
		if b != null:
			_exige(b.get_combined_minimum_size().y >= 44.0, \
					"S6: botón '%s' con táctil %.0f px < 44" % [b.name, b.get_combined_minimum_size().y])
	# Tarjetas: cada una lleva flecha de nivel (N.x → N.y) o NUEVO.
	var contenedor: Node = panel.get("_contenedor")
	var tarjetas := 0
	if contenedor != null:
		for tarjeta in contenedor.get_children():
			tarjetas += 1
			var txt := _t2_texto_arbol(tarjeta)
			_exige(txt.contains("→") or txt.contains(tr("CARD_NUEVO")), \
					"S6: la tarjeta no muestra flecha (N.x → N.y) ni NUEVO: '%s'" % txt)
	_exige(tarjetas == 3, "S6: el panel no ofrece 3 tarjetas (%d)" % tarjetas)
	# OMITIR otorga +50 XP reales (nivel 21 necesita 65: no hay otra subida).
	_gs.set("xp", 0)
	var nivel_antes := int(_gs.get("nivel"))
	panel.call("_omitir")
	await process_frame
	_exige(int(_gs.get("nivel")) == nivel_antes, "S6: OMITIR subió de nivel (debería dar solo +50 XP)")
	_exige(int(_gs.get("xp")) == 50, "S6: OMITIR no otorgó +50 XP (xp = %d)" % int(_gs.get("xp")))
	_exige(not bool(panel.call("esta_abierto")), "S6: el panel no se cerró al omitir")
	main.queue_free()
	_gs.set("etapa_solicitada", -1)
	_gs.call("set_state", 0)
	await process_frame

# --- Fase 1, T2: estáticos ----------------------------------------------------

func _comprobar_fase1_t2() -> void:
	# La escena principal debe ser la partida (main.tscn), no el boot.
	_exige(ResourceLoader.exists("res://scenes/main.tscn"), "falta scenes/main.tscn")
	_exige(str(ProjectSettings.get_setting("application/run/main_scene")) == "res://scenes/main.tscn",
			"run/main_scene no es res://scenes/main.tscn")
	# Escenas modulares.
	for r in ["scenes/player.tscn", "scenes/gusano.tscn", "scenes/hud.tscn", "scenes/ping_proyectil.tscn"]:
		_exige(ResourceLoader.exists("res://" + r), "falta " + r)
	# Scripts de los sistemas de T2.
	for r in [
		"scripts/main.gd",
		"scripts/player/player.gd",
		"scripts/enemies/gusano.gd",
		"scripts/weapons/weapon_data.gd",
		"scripts/weapons/ping_proyectil.gd",
		"scripts/systems/spatial_grid.gd",
		"scripts/systems/pool_nodos.gd",
		"scripts/systems/spawner.gd",
		"scripts/systems/touch_joystick.gd",
		"scripts/systems/bytes.gd",
		"scripts/ui/hud.gd",
		"scripts/ui/damage_numbers.gd",
	]:
		_exige(FileAccess.file_exists("res://" + r), "falta " + r)
	# Datos del arma Ping.exe (WeaponData .tres).
	var wd = load("res://resources/weapons/ping_exe.tres")
	_exige(wd != null, "falta resources/weapons/ping_exe.tres")
	if wd != null:
		for campo in ["dano", "cadencia", "proyectiles", "penetracion", "velocidad", "prob_critico", "mult_critico", "rango"]:
			_exige(wd.get(campo) != null, "WeaponData sin campo " + campo)

# --- Fase 2: estáticos ---------------------------------------------------------

const ARMAS_FASE2: Array[String] = [
	"ping_exe", "firewall_dll", "pulso_emp", "scan_beam", "antivirus_dron", "sudo_strike",
	"ping_of_death", "great_firewall", "blackout", "deep_scan",
]
const PASIVOS_FASE2: Array[String] = ["ram_extra", "cpu_overclock", "ssd", "ventilador", "cable_usb", "fuente_poder"]

func _comprobar_fase2() -> void:
	# Armas (base + evoluciones) como .tres con WeaponData y niveles de dato.
	for r in ARMAS_FASE2:
		var ruta := "res://resources/weapons/%s.tres" % r
		var wd = null
		if ResourceLoader.exists(ruta):
			wd = load(ruta)
		_exige(wd != null, "falta " + ruta)
		if wd != null:
			var niveles = wd.get("niveles")
			_exige(niveles != null and niveles.size() >= 1, ruta + " sin niveles de WeaponStats")
			_exige(wd.get("modo") != null, ruta + " sin modo de disparo")
	# Pasivos como .tres con PassiveData.
	for r in PASIVOS_FASE2:
		var ruta := "res://resources/passives/%s.tres" % r
		var pd = null
		if ResourceLoader.exists(ruta):
			pd = load(ruta)
		_exige(pd != null, "falta " + ruta)
		if pd != null:
			_exige(pd.get("id") != null and str(pd.get("id")) != "", ruta + " sin id")
			_exige(int(pd.get("nivel_max")) >= 2, ruta + " sin nivel_max")
	# Scripts y escenas del gameplay de Fase 2.
	for r in [
		"scripts/weapons/arsenal.gd", "scripts/weapons/weapon_stats.gd",
		"scripts/weapons/onda_efecto.gd", "scripts/fx/chispa.gd",
		"scripts/passives/passive_data.gd", "scripts/systems/sorteo.gd",
		"scripts/ui/level_up_panel.gd", "scenes/level_up_panel.tscn",
		"scenes/onda_efecto.tscn", "scenes/chispa.tscn",
	]:
		_exige(FileAccess.file_exists("res://" + r), "falta " + r)
	# GameState guarda semilla y cuarentena (sorteo determinista por partida).
	if _gs != null:
		_exige(_gs.get("semilla") != null, "GameState sin semilla")
		_exige(_gs.get("cuarentena") != null, "GameState sin cuarentena")
	# Sorteo determinista: misma semilla -> mismas opciones; cuarentena respetada.
	_comprobar_sorteo()
	# Sfx de disparo por arma nueva.
	for n in ["disparo_firewall", "disparo_emp", "disparo_scan", "disparo_dron", "disparo_sudo"]:
		_exige(_hay_audio("sfx", n + "_1"), "falta sfx " + n + "_1")
	# Sprites provisionales: iconos de armas/pasivos y proyectiles nuevos.
	for r in _rutas_sprites_fase2():
		_exige(FileAccess.file_exists("res://assets/" + r), "falta assets/" + r)
	# Textos nuevos es/en.
	_exige(tr("PANEL_TITLE") == "Actualización disponible", "tr(PANEL_TITLE) != mensaje es")
	_exige(tr("BTN_REINTENTAR") == "Reintentar", "tr(BTN_REINTENTAR) != es")
	_exige(tr("BTN_CUARENTENA") == "Poner en cuarentena", "tr(BTN_CUARENTENA) != es")
	_exige(tr("BTN_OMITIR") == "Omitir", "tr(BTN_OMITIR) != es")
	TranslationServer.set_locale("en")
	_exige(tr("PANEL_TITLE") == "Update available", "tr(PANEL_TITLE) != mensaje en")
	TranslationServer.set_locale("es")

func _rutas_sprites_fase2() -> Array[String]:
	var r: Array[String] = []
	for a in ["ping", "firewall", "emp", "scan", "dron", "sudo", "ping_of_death", "great_firewall", "blackout", "deep_scan"]:
		r.append("ui/icono_arma_%s.png" % a)
	for p in ["ram", "cpu", "ssd", "ventilador", "usb", "power"]:
		r.append("ui/icono_pasivo_%s.png" % p)
	r.append("sprites/proyectil_sudo.png")
	r.append("sprites/proyectil_dron.png")
	r.append("sprites/onda_anillo.png")
	return r

func _fixture_sorteo(cuarentena: Array[String] = []) -> Dictionary:
	var armas: Array = []
	var todas_armas: Array = []
	for r in ARMAS_FASE2:
		var ruta := "res://resources/weapons/%s.tres" % r
		todas_armas.append(ruta)
	armas.append({"ruta": "res://resources/weapons/ping_exe.tres", "nivel": 2, "nivel_max": 5})
	var pasivos: Array = []
	var todos_pasivos: Array = []
	for r in PASIVOS_FASE2:
		var ruta := "res://resources/passives/%s.tres" % r
		todos_pasivos.append(ruta)
	pasivos.append({"ruta": "res://resources/passives/ram_extra.tres", "nivel": 1, "nivel_max": 5})
	return {
		"semilla": 12345, "reintentos": 0,
		"armas": armas, "pasivos": pasivos,
		"cuarentena": cuarentena,
		"evolucion": "",
		"max_armas": 6, "max_pasivos": 6,
		"todas_armas": todas_armas, "todos_pasivos": todos_pasivos,
	}

func _comprobar_sorteo() -> void:
	var ruta_script := "res://scripts/systems/sorteo.gd"
	if not ResourceLoader.exists(ruta_script):
		return # ya reportado como falta
	var s = load(ruta_script)
	var f := _fixture_sorteo()
	var a: Array = s.call("generar", f)
	var b: Array = s.call("generar", _fixture_sorteo())
	_exige(a.size() == 3, "el sorteo no devuelve 3 opciones (%d)" % a.size())
	_exige(JSON.stringify(a) == JSON.stringify(b), "el sorteo no es determinista con la misma semilla")
	# Sin duplicados.
	var vistos := {}
	var duplicado := false
	for o in a:
		var id: String = o.get("id")
		if vistos.has(id):
			duplicado = true
		vistos[id] = true
	_exige(not duplicado, "el sorteo devolvió opciones duplicadas")
	# Cuarentena: la opción excluida no vuelve a salir.
	if not a.is_empty():
		var id_excluida: String = a[0].get("id")
		var excluida: Array[String] = [id_excluida]
		for c in range(5):
			var f2 := _fixture_sorteo(excluida)
			f2["reintentos"] = c
			var r: Array = s.call("generar", f2)
			for o in r:
				_exige(str(o.get("id")) != id_excluida,
						"la opción en cuarentena (%s) siguió saliendo en el sorteo" % id_excluida)

# --- T5 (S1/S4): descripciones en los Resources --------------------------------

## Cada WeaponData/PassiveData lleva clave de descripción y genera texto no
## vacío en es y en, con números reales del recurso y sin claves sin resolver.
func _comprobar_descripciones() -> void:
	print("-- T5: descripciones de armas y pasivos (S1/S4) --")
	for r in ARMAS_FASE2:
		var ruta := "res://resources/weapons/%s.tres" % r
		var wd = null
		if ResourceLoader.exists(ruta):
			wd = load(ruta)
		if wd == null:
			continue # ya reportado como falta
		_exige(wd.has_method("descripcion"), ruta + ": WeaponData sin descripcion()")
		_exige(str(wd.get("descripcion_clave")) != "", ruta + ": WeaponData sin descripcion_clave")
		if not wd.has_method("descripcion"):
			continue
		TranslationServer.set_locale("es")
		var d_es: String = str(wd.call("descripcion"))
		var d_es_m: String = str(wd.call("descripcion", 1, 2))
		TranslationServer.set_locale("en")
		var d_en: String = str(wd.call("descripcion"))
		_exige(d_es != "", ruta + ": descripción es vacía")
		_exige(d_en != "", ruta + ": descripción en vacía")
		_exige(d_es_m != "", ruta + ": descripción de mejora es vacía")
		_exige(_tiene_numero(d_es), ruta + ": descripción es sin números")
		_exige(not _clave_filtrada(d_es, ["DESC_", "STAT_"]), \
				ruta + ": clave de traducción sin resolver en es (%s)" % d_es)
		_exige(not _clave_filtrada(d_en, ["DESC_", "STAT_"]), \
				ruta + ": clave de traducción sin resolver en en (%s)" % d_en)
	for r in PASIVOS_FASE2:
		var ruta := "res://resources/passives/%s.tres" % r
		var pd = null
		if ResourceLoader.exists(ruta):
			pd = load(ruta)
		if pd == null:
			continue
		_exige(pd.has_method("descripcion"), ruta + ": PassiveData sin descripcion()")
		_exige(str(pd.get("descripcion_clave")) != "", ruta + ": PassiveData sin descripcion_clave")
		if not pd.has_method("descripcion"):
			continue
		TranslationServer.set_locale("es")
		var d_es: String = str(pd.call("descripcion"))
		var d_es_m: String = str(pd.call("descripcion", 1, 2))
		TranslationServer.set_locale("en")
		var d_en: String = str(pd.call("descripcion"))
		_exige(d_es != "", ruta + ": descripción es vacía")
		_exige(d_en != "", ruta + ": descripción en vacía")
		_exige(d_es_m != "", ruta + ": descripción de mejora es vacía")
		_exige(_tiene_numero(d_es), ruta + ": descripción es sin números")
		_exige(not _clave_filtrada(d_es, ["DESC_", "EF_"]), \
				ruta + ": clave de traducción sin resolver en es (%s)" % d_es)
		_exige(not _clave_filtrada(d_en, ["DESC_", "EF_"]), \
				ruta + ": clave de traducción sin resolver en en (%s)" % d_en)
	TranslationServer.set_locale("es")

func _tiene_numero(s: String) -> bool:
	for c in s:
		if c >= "0" and c <= "9":
			return true
	return false

func _clave_filtrada(s: String, prefijos: Array) -> bool:
	for p in prefijos:
		if s.contains(str(p)):
			return true
	return false

# --- T5 (S3): variedad de categorías en el sorteo --------------------------------

## Con arsenal mixto (>=3 categorías disponibles) las 3 opciones salen de
## categorías distintas (varias semillas). Con arsenal casi completo solo
## quedan categorías de mejora y la cuarentena se respeta.
func _comprobar_sorteo_variedad() -> void:
	print("-- T5: variedad de categorías en el sorteo (S3) --")
	var ruta_script := "res://scripts/systems/sorteo.gd"
	if not ResourceLoader.exists(ruta_script):
		return # ya reportado como falta
	var s = load(ruta_script)
	# (b1) Arsenal mixto: 1 arma equipada subible + 5 armas nuevas, 1 pasivo
	# equipado subible + 5 pasivos nuevos → 4 categorías disponibles.
	for semilla in [1, 7, 42, 999, 12345, 65535]:
		var f := _fixture_sorteo()
		f["semilla"] = semilla
		var r: Array = s.call("generar", f)
		_exige(r.size() == 3, "sorteo mixto semilla %d: no devolvió 3 opciones (%d)" % [semilla, r.size()])
		var tipos := {}
		for o in r:
			tipos[str(o.get("tipo", ""))] = true
		_exige(tipos.size() == 3, "sorteo mixto semilla %d: %d categorías distintas (esperaba 3): %s" \
				% [semilla, tipos.size(), JSON.stringify(r)])
	# (b2) Arsenal casi completo: 6 armas equipadas (5 subibles, 1 al máximo)
	# y 6 pasivos al máximo → sin huecos nuevos; solo categoría arma_nivel.
	var f2 := _fixture_sorteo()
	f2["armas"] = []
	for i in range(6):
		var ruta := "res://resources/weapons/%s.tres" % ARMAS_FASE2[i]
		f2["armas"].append({"ruta": ruta, "nivel": 1 if i < 5 else 5, "nivel_max": 5})
	f2["pasivos"] = []
	for r in PASIVOS_FASE2:
		f2["pasivos"].append({"ruta": "res://resources/passives/%s.tres" % r, "nivel": 5, "nivel_max": 5})
	var excluidas: Array[String] = [
			"arma_nivel:" + str(f2["armas"][0]["ruta"]),
			"arma_nivel:" + str(f2["armas"][1]["ruta"]),
		]
	f2["cuarentena"] = excluidas
	for semilla in [3, 77, 2024]:
		f2["semilla"] = semilla
		var r2: Array = s.call("generar", f2)
		_exige(r2.size() == 3, "casi completo semilla %d: %d opciones" % [semilla, r2.size()])
		for o in r2:
			_exige(not excluidas.has(str(o.get("id"))), \
					"casi completo: la opción en cuarentena (%s) salió" % str(o.get("id")))
			_exige(str(o.get("tipo")) == "arma_nivel", \
					"casi completo: tipo inesperado (%s) con arsenal completo" % str(o.get("tipo")))

# --- Bugfix orientación/panel (T4, S1-S5): encaje y encadenado ----------------

## (a) El rectángulo del panel con 3 opciones debe caber dentro del viewport
## vertical y estar centrado horizontalmente. (b) Subidas de nivel encadenadas
## (>=5 seguidas) aceptando siempre la primera opción: nivel final >= 6, el
## juego se reanuda tras cada cierre y GameState.panel_nivel vuelve a false.
func _comprobar_panel_nivel() -> void:
	print("-- Panel de nivel: encaje en viewport 180x320 + encadenado --")
	# El headless arranca con una ventana cuadrada; se fuerza el override de
	# ventana del proyecto (540x960, múltiplo entero x3) para que el rect
	# visible coincida con el viewport base 180x320 como en la ejecución real.
	root.size = Vector2i(540, 960)
	await process_frame
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	# Aislamiento (T8): el panel es una prueba de UI/flujo; una partida nueva
	# garantiza nivel/XP/infección limpios (sin residuos de comprobaciones
	# anteriores, p. ej. la infección residual que recortaría la XP exacta del
	# primer ganar_xp) y semilla fija para el sorteo.
	_gs.call("nueva_partida", SEMILLA_FIJA)
	# Mundo congelado (time_scale 0): la prueba es de UI/flujo, no de
	# gameplay; así ninguna baja suelta da XP y altera el encadenado.
	Engine.time_scale = 0.0
	var panel: Node = main.get_node_or_null("PanelNivel")
	_exige(panel != null, "main.tscn sin nodo PanelNivel")
	if panel == null:
		main.queue_free()
		return
	var vp: Vector2 = root.get_visible_rect().size
	_exige(vp == Vector2(180, 320), "visible rect != 180x320 (es %s)" % vp)
	# (a) Abrir el panel con 3 opciones y medir su rectángulo.
	_gs.call("ganar_xp", int(_gs.call("xp_necesaria")))
	await process_frame
	_exige(bool(panel.call("esta_abierto")), "el panel no se abrió al subir de nivel")
	var opciones: Array = panel.get("_opciones")
	_exige(opciones.size() == 3, "el panel no ofrece 3 opciones (%d)" % opciones.size())
	if not panel.has_method("rectangulo_panel"):
		fallos.append("el panel no expone rectangulo_panel() para la comprobación de encaje")
	else:
		var rect: Rect2 = panel.call("rectangulo_panel")
		_exige(rect.position.x >= -0.5 and rect.position.y >= -0.5 \
				and rect.end.x <= vp.x + 0.5 and rect.end.y <= vp.y + 0.5, \
				"el panel desborda el viewport %s: rect %s" % [vp, rect])
		_exige(absf(rect.get_center().x - vp.x * 0.5) <= 1.0, \
				"el panel no está centrado horizontalmente (centro %.1f, viewport %.1f)" % [rect.get_center().x, vp.x * 0.5])
	# (c) T5/S2: regenerar tarjetas (Reintentar) deja el container solo con
	# las opciones actuales: las viejas se retiran YA (no quedan huérfanas).
	panel.call("_reintentar")
	var contenedor: Node = panel.get("_contenedor")
	_exige(contenedor != null, "el panel no expone _contenedor")
	if contenedor != null:
		var opciones_n: Array = panel.get("_opciones")
		var visibles := 0
		for h in contenedor.get_children():
			if h.visible:
				visibles += 1
		_exige(contenedor.get_child_count() == opciones_n.size(), \
				"quedaron tarjetas huérfanas tras Reintentar (%d hijos, %d opciones)" \
				% [contenedor.get_child_count(), opciones_n.size()])
		_exige(visibles == opciones_n.size(), \
				"tras Reintentar hay %d tarjetas visibles y %d opciones" % [visibles, opciones_n.size()])
	# (b) Encadenado: 5 subidas de nivel seguidas aceptando la primera opción.
	for i in 5:
		if not bool(panel.call("esta_abierto")):
			_gs.call("ganar_xp", int(_gs.call("xp_necesaria")))
			await process_frame
		_exige(bool(panel.call("esta_abierto")), "el panel no se abrió en la subida encadenada %d" % (i + 1))
		panel.call("aceptar_primera_para_prueba")
		await process_frame
		_exige(bool(_gs.call("jugando")), "el juego no se reanudó tras aceptar (iteración %d)" % (i + 1))
		_exige(not bool(_gs.get("panel_nivel")), "GameState.panel_nivel quedó en true tras aceptar (iteración %d)" % (i + 1))
	_exige(int(_gs.get("nivel")) >= 6, "nivel final %d < 6 tras encadenar subidas" % int(_gs.get("nivel")))
	Engine.time_scale = 1.0
	main.queue_free()
	await process_frame

# --- Simulación determinista de paso fijo (T12, S2/S3) ---------------------------

## El motor va congelado durante la simulación determinista: time_scale 0
## (delta 0 en todas partes) + pausa (el motor no llama a
## _process/_physics_process en los nodos pausables; GameState, que es ALWAYS,
## recibe delta 0 y no avanza el tiempo). El arnés conduce los sistemas a mano
## en orden de árbol (física y luego proceso), sólo en los nodos que el motor
## procesaría (bandera de proceso: los nodos libres del pool quedan fuera).
var _sim_metodos := {} # Script -> {"_process": bool, "_physics_process": bool}
var _sim_cand_fisica: Array[Node] = []
var _sim_cand_proceso: Array[Node] = []

func _sim_congelar() -> void:
	Engine.time_scale = 0.0
	paused = true

func _sim_descongelar() -> void:
	Engine.time_scale = 1.0
	paused = false

## Recalcula la lista de nodos cuyo script define _process/_physics_process
## (una vez por frame; la bandera de proceso se filtra por paso, así los nodos
## del pool pedidos/devueltos a mitad de frame también son correctos).
func _sim_recalcular_nodos() -> void:
	_sim_cand_fisica.clear()
	_sim_cand_proceso.clear()
	_sim_walk(root)

func _sim_walk(n: Node) -> void:
	var s: Script = n.get_script()
	if s != null:
		var info: Dictionary = _sim_metodos.get(s, {})
		if info.is_empty():
			info = {"_process": false, "_physics_process": false}
			for m in s.get_script_method_list():
				var nombre := str(m.get("name"))
				if nombre == "_process":
					info["_process"] = true
				elif nombre == "_physics_process":
					info["_physics_process"] = true
			_sim_metodos[s] = info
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

# --- Fase 1, T2: simulación acelerada de una partida --------------------------

## Simulación determinista de paso fijo (T12/S2-S3): el motor va congelado y
## el arnés conduce cada sistema a mano con PASO_FIJO (orden de árbol). El
## desarrollo de la partida (nivel, arsenal, bajas) ya no depende del pacing
## real (FPS headless) y es reproducible con SEMILLA_FIJA. Las aserciones son
## las mismas que antes; sólo se retira la medición de FPS (dependía del
## pacing real y no es una aserción).
func _simular_partida() -> void:
	print("-- Simulación de partida (paso fijo determinista %.0f Hz, semilla %d) --" % [1.0 / PASO_FIJO, SEMILLA_FIJA])
	var main = load("res://scenes/main.tscn").instantiate()
	# Partida determinista: semilla fija (el mundo se siembra desde ella) y
	# arranque directo (omitir_menu: el flujo de menús se comprueba aparte).
	main.set("semilla_partida", SEMILLA_FIJA)
	main.set("omitir_menu", true)
	# El motor se congela INMEDIATAMENTE (elegir_etapa reanuda el árbol en
	# set_state, por eso se vuelve a congelar tras el add_child): cualquier
	# frame del motor antes del paso fijo movería a los enemigos y avanzaría
	# el tiempo con el delta real (pacing) y rompería la reproducibilidad.
	root.add_child(main)
	_sim_congelar()
	await process_frame
	await process_frame
	var jugador: Node = main.get_node_or_null("Jugador")
	var pool: Node = main.get_node_or_null("Enemigos/Pool")
	_exige(jugador != null, "main.tscn sin nodo Jugador")
	_exige(pool != null, "main.tscn sin pool de enemigos en Enemigos/Pool")
	if jugador == null or pool == null:
		_sim_descongelar()
		main.queue_free()
		_gs.call("set_state", 0)
		await process_frame
		return
	# Gancho de prueba: el jugador sobrevive para poder medir escaneo y bajas.
	jugador.set("invulnerable", true)
	var panel = main.get_node_or_null("PanelNivel")
	var proy_pool: Node = main.get_node_or_null("Proyectiles")
	var total_proy := 0
	var max_proy_activos := 0
	if proy_pool != null:
		total_proy = int(proy_pool.get("total"))
	var aceptadas := 0
	# El primer frame del motor tras congelar entrega a los nodos ALWAYS
	# (GameState) un delta residual del pacing real (el frame pesado del
	# add_child): tiempo/infección quedan contaminados con un valor no
	# determinista. nueva_partida los dejó a 0 y sólo ese frame los tocó:
	# se re-zero para que el paso fijo arranque desde un estado reproducible.
	_gs.set("tiempo", 0.0)
	_gs.set("infeccion", 0.0)
	# Paso fijo manual (el motor ya va congelado desde el add_child).
	_sim_recalcular_nodos()
	var t0 := Time.get_ticks_msec()
	var max_activos := 0
	var pasos := 0
	var limite_pasos := int(float(_gs.get("duracion_partida")) * 60.0) + 600
	var desbordo := false
	while float(_gs.call("progreso_escaneo")) < 1.0:
		if pasos >= limite_pasos or (Time.get_ticks_msec() - t0) / 1000.0 > LIMITE_PARED_S:
			desbordo = true
			break
		if panel != null and bool(panel.call("esta_abierto")):
			# Prueba: aceptar siempre la primera opción de mejora.
			panel.call("aceptar_primera_para_prueba")
			aceptadas += 1
			paused = true # cerrar_panel_nivel reanuda el árbol; se vuelve a congelar
		if not bool(_gs.call("jugando")):
			break # FIN: la partida ya no avanza
		for i in PASOS_POR_FRAME:
			_sim_paso()
			pasos += 1
			if pasos >= limite_pasos or not bool(_gs.call("jugando")):
				break
		# El pool está pre-instanciado: nunca debe crecer más allá de su máximo.
		max_activos = maxi(max_activos, int(pool.get("activos")))
		if max_activos > int(pool.get("total")):
			fallos.append("el pool de enemigos superó su máximo (%d > %d)" % [max_activos, int(pool.get("total"))])
			break
		if proy_pool != null:
			_exige(int(proy_pool.get("total")) == total_proy,
					"el pool de proyectiles creció durante la partida (%d != %d)" % [int(proy_pool.get("total")), total_proy])
			max_proy_activos = maxi(max_proy_activos, int(proy_pool.get("activos")))
		await process_frame
	_sim_descongelar()
	if desbordo:
		fallos.append("la simulación no terminó en %d pasos fijos (%.0f s reales, escaneo al %.1f %%)"
				% [limite_pasos, (Time.get_ticks_msec() - t0) / 1000.0, float(_gs.call("progreso_escaneo")) * 100.0])
	var total_pool: int = int(pool.get("total"))
	print("   pasos fijos: %d | tiempo de juego: %.0f s | bajas: %d | nivel: %d | población máx: %d / pool %d | mejoras aceptadas: %d | proyectiles máx: %d / pool %d"
			% [pasos, float(_gs.get("tiempo")), int(_gs.get("bajas")), int(_gs.get("nivel")), max_activos, total_pool,
				aceptadas, max_proy_activos, total_proy])
	_exige(float(_gs.call("progreso_escaneo")) >= 1.0, "el escaneo no llegó a 100 %")
	_exige(int(_gs.get("bajas")) > 0, "el contador de bajas no subió durante la partida")
	_exige(max_activos <= total_pool, "hubo más enemigos activos (%d) que el pool (%d)" % [max_activos, total_pool])
	_exige(bool(_gs.call("ha_terminado")), "la partida no terminó en FIN al llegar el escaneo a 100 %")
	# Fase 2: la subida de nivel automática debe dejar armas y pasivos equipados.
	_exige(aceptadas >= 3, "el panel de nivel no ofreció/mejoras aceptadas (aceptadas: %d, nivel: %d)" % [aceptadas, int(_gs.get("nivel"))])
	_exige(int(_gs.get("nivel")) >= 5, "la partida no subió de nivel 5 (nivel final: %d)" % int(_gs.get("nivel")))
	var arsenal: Node = jugador.get_node_or_null("Arsenal")
	_exige(arsenal != null, "Jugador sin nodo Arsenal")
	if arsenal != null:
		var armas: Array = arsenal.get("armas")
		var pasivos: Array = arsenal.get("pasivos")
		_exige(armas.size() >= 2, "el arsenal acaba con menos de 2 armas (%d)" % armas.size())
		_exige(pasivos.size() >= 1, "el arsenal acaba sin pasivos")
		_exige(armas.size() <= 6 and pasivos.size() <= 6, "el arsenal superó los límites (armas %d, pasivos %d)" % [armas.size(), pasivos.size()])
	if proy_pool != null:
		_exige(int(proy_pool.get("total")) == total_proy, "el pool de proyectiles cambió de tamaño al final")
		_exige(max_proy_activos <= total_proy, "hubo más proyectiles activos (%d) que el pool (%d)" % [max_proy_activos, total_proy])
	main.queue_free()
	await process_frame

# --- Fase 3, T6: enemigos nuevos, élites y jefe Kernel Corrupto (S1/S2/S9) ----

const ENEMIGOS_FASE3: Array[String] = ["troyano", "popup", "spam", "bug", "ransomware"]
const TODOS_ENEMIGOS_FASE3: Array[String] = ["gusano", "troyano", "popup", "spam", "bug", "ransomware"]

## El Gusano es anterior a T6: su escena sigue en scenes/ (la usa main.tscn).
func _ruta_escena_enemigo(tipo: String) -> String:
	if tipo == "gusano":
		return "res://scenes/gusano.tscn"
	return "res://scenes/enemies/%s.tscn" % tipo

## Estáticos: scripts, escenas, sprites, sfx y textos de T6.
func _comprobar_fase3_archivos() -> void:
	for e in TODOS_ENEMIGOS_FASE3:
		_exige(FileAccess.file_exists("res://scripts/enemies/%s.gd" % e), "falta scripts/enemies/%s.gd" % e)
		_exige(ResourceLoader.exists(_ruta_escena_enemigo(e)), "falta %s" % _ruta_escena_enemigo(e))
	for e in ["kernel_corrupto", "proyectil_jefe"]:
		_exige(FileAccess.file_exists("res://scripts/enemies/%s.gd" % e), "falta scripts/enemies/%s.gd" % e)
		_exige(ResourceLoader.exists("res://scenes/enemies/%s.tscn" % e), "falta scenes/enemies/%s.tscn" % e)
	_exige(FileAccess.file_exists("res://scripts/enemies/enemy_base.gd"), "falta scripts/enemies/enemy_base.gd")
	_exige(FileAccess.file_exists("res://scripts/enemies/test_arena.gd"), "falta scripts/enemies/test_arena.gd")
	_exige(ResourceLoader.exists("res://scenes/enemies/test_arena.tscn"), "falta scenes/enemies/test_arena.tscn")
	# La arena de pruebas es sólo de desarrollo: main.tscn no debe referenciarla.
	var main_txt := FileAccess.get_file_as_string("res://scenes/main.tscn")
	_exige(not main_txt.contains("test_arena"), "main.tscn referencia test_arena (sólo desarrollo)")
	# Sprites: walk y muerte con >= 4 frames por enemigo, y frames propios del jefe (S9).
	for e in TODOS_ENEMIGOS_FASE3 + ["kernel_corrupto"]:
		for anim in ["walk", "death"]:
			for i in 4:
				var ruta := "res://assets/sprites/%s_%s_%d.png" % [e, anim, i]
				_exige(FileAccess.file_exists(ruta), "falta " + ruta)
	_exige(FileAccess.file_exists("res://assets/sprites/proyectil_jefe.png"), "falta assets/sprites/proyectil_jefe.png")
	# Sfx placeholder nuevos (S9).
	for n in ["aparicion_popup", "explota_popup", "explosion_troyano", "rugido_jefe", "disparo_jefe", "cripto_bonus"]:
		_exige(_hay_audio("sfx", n + "_1"), "falta sfx " + n + "_1")
	# Nombres con clave tr() es/en (S9).
	var claves := ["ENEMIGO_GUSANO", "ENEMIGO_TROYANO", "ENEMIGO_POPUP", "ENEMIGO_SPAM", \
			"ENEMIGO_BUG", "ENEMIGO_RANSOMWARE", "JEFE_KERNEL_CORRUPTO"]
	TranslationServer.set_locale("es")
	for c in claves:
		_exige(tr(c) != c and tr(c) != "", "falta traducción es de " + c)
	TranslationServer.set_locale("en")
	for c in claves:
		_exige(tr(c) != c and tr(c) != "", "falta traducción en de " + c)
	TranslationServer.set_locale("es")
	# Estadísticas base por enemigo (constante ESTADISTICAS): perfiles distintos.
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
			for campo in ["vida", "velocidad", "dano_contacto"]:
				_exige(est[e].has(campo), "%s.gd: ESTADISTICAS sin %s" % [e, campo])
	if est.size() == ENEMIGOS_FASE3.size():
		var vida_max := ""
		var vida_min := ""
		var vel_max := ""
		for e in est:
			if vida_max == "" or float(est[e]["vida"]) > float(est[vida_max]["vida"]):
				vida_max = e
			if vida_min == "" or float(est[e]["vida"]) < float(est[vida_min]["vida"]):
				vida_min = e
			if vel_max == "" or float(est[e]["velocidad"]) > float(est[vel_max]["velocidad"]):
				vel_max = e
		_exige(vida_max == "troyano", "el tanque de vida no es troyano (%s)" % vida_max)
		_exige(vel_max == "spam" and vida_min == "spam", \
				"el enjambre rápido no es spam (velocidad máx: %s, vida mín: %s)" % [vel_max, vida_min])
		_exige(float(est["troyano"]["velocidad"]) < float(est["popup"]["velocidad"]), \
				"troyano no es más lento que popup")

## API común de EnemyBase y comportamiento de los 6 enemigos (gusano incluido).
func _comprobar_fase3_api() -> void:
	var base = null
	if FileAccess.file_exists("res://scripts/enemies/enemy_base.gd"):
		base = load("res://scripts/enemies/enemy_base.gd")
	_exige(base != null, "no se pudo cargar enemy_base.gd")
	var mult_elite := 8.0
	if base != null:
		mult_elite = float(base.get_script_constant_map().get("ELITE_VIDA_MULT", 8.0))
	# Todos los enemigos heredan directamente de EnemyBase.
	for e in TODOS_ENEMIGOS_FASE3:
		var s = null
		if FileAccess.file_exists("res://scripts/enemies/%s.gd" % e):
			s = load("res://scripts/enemies/%s.gd" % e)
		_exige(s != null and s.get_base_script() == base, "%s.gd no hereda directamente de EnemyBase" % e)
	# La API común se comprueba sobre una instancia (has_method/has_signal no
	# resuelven los métodos del script desde el recurso Script).
	var muestra: Node2D = null
	if ResourceLoader.exists(_ruta_escena_enemigo("gusano")):
		muestra = load(_ruta_escena_enemigo("gusano")).instantiate()
		root.add_child(muestra)
		await process_frame
	if muestra != null:
		for m in ["reset", "morir", "esta_muerto", "recibir_dano", "aturdir", "sembrar", "iniciar", "aplicar_elite"]:
			_exige(muestra.has_method(m), "EnemyBase sin método %s" % m)
		_exige(muestra.has_signal("muerta"), "EnemyBase sin señal muerta(tipo, posicion, es_elite)")
		muestra.queue_free()
		await process_frame
	# La partida debe estar en curso para que los enemigos se procesen.
	_gs.call("nueva_partida", -1)
	var grid = load("res://scripts/systems/spatial_grid.gd").new()
	root.add_child(grid)
	var objetivo := Node2D.new()
	objetivo.global_position = Vector2(90.0, 160.0)
	root.add_child(objetivo)
	# Stub de jugador (grupo "jugador") para la explosión del Popup.
	var stub_script := GDScript.new()
	stub_script.source_code = "extends Node2D\nvar dano_recibido := 0.0\nfunc recibir_dano(cantidad: float) -> void:\n\tdano_recibido += cantidad\n"
	stub_script.reload()
	var stub := Node2D.new()
	stub.set_script(stub_script)
	stub.global_position = Vector2(90.0, 160.0)
	stub.add_to_group("jugador")
	root.add_child(stub)
	for e in TODOS_ENEMIGOS_FASE3:
		await _comprobar_enemigo(e, base, mult_elite, grid, objetivo, stub)
	# Limpieza: ningún nodo de prueba sobrevive a la comprobación.
	grid.queue_free()
	objetivo.queue_free()
	stub.queue_free()
	await process_frame

func _comprobar_enemigo(tipo: String, base, mult_elite: float, grid: Node, objetivo: Node2D, stub: Node) -> void:
	if not ResourceLoader.exists(_ruta_escena_enemigo(tipo)):
		return # ya reportado como falta
	var escena = load(_ruta_escena_enemigo(tipo))
	var pool = load("res://scripts/systems/pool_nodos.gd").new()
	pool.escena = escena
	pool.tamano = 4
	root.add_child(pool)
	await process_frame
	var n: Node2D = pool.pedir()
	_exige(n != null, "%s: el pool no devolvió nodo" % tipo)
	if n == null:
		pool.queue_free()
		await process_frame
		return
	# Animaciones con >= 4 frames (walk y death).
	var sprite: AnimatedSprite2D = n.get("_sprite")
	_exige(sprite != null and sprite.sprite_frames != null, "%s sin Sprite/SpriteFrames" % tipo)
	if sprite != null and sprite.sprite_frames != null:
		_exige(sprite.sprite_frames.get_frame_count("walk") >= 4, "%s: walk con < 4 frames" % tipo)
		_exige(sprite.sprite_frames.get_frame_count("death") >= 4, "%s: death con < 4 frames" % tipo)
	# Reset (API común de pool) y registro en la rejilla espacial.
	var stats := {
		"vida": 100.0, "velocidad": 40.0, "dano_contacto": 10.0,
		"grid": grid, "jugador": objetivo, "pool": pool,
	}
	n.call("reset", Vector2(40.0, 40.0), stats)
	_exige(not bool(n.call("esta_muerto")), "%s: esta_muerto() == true tras reset" % tipo)
	_exige(float(n.get("vida")) > 0.0, "%s: vida <= 0 tras reset" % tipo)
	var cerca: Array = grid.consultar_circulo(n.global_position, 6.0)
	_exige(cerca.has(n), "%s: no registrado en la rejilla tras reset" % tipo)
	# Comportamientos específicos (con el nodo aún vivo).
	if tipo == "popup":
		await _comprobar_ciclo_popup(n)
	if tipo == "bug":
		await _comprobar_zigzag_bug(n, objetivo)
	# Muerte: señal muerta(tipo, posicion, es_elite) y esta_muerto().
	var senal: Array = []
	if n.has_signal("muerta"):
		n.connect("muerta", func(t: String, p: Vector2, elite: bool) -> void: senal.append([t, p, elite]))
	var antes_dano := float(stub.get("dano_recibido"))
	if tipo == "popup":
		n.global_position = stub.global_position + Vector2(10.0, 0.0)
	# Daño letal generoso: el ransomware de élite parte con vida x8.
	var dano_letal := float(n.get("vida")) * 10.0 + 100.0
	var murio := bool(n.call("recibir_dano", dano_letal))
	_exige(murio, "%s: recibir_dano(%d) no devolvió true al matar" % [tipo, int(dano_letal)])
	_exige(bool(n.call("esta_muerto")), "%s: esta_muerto() == false tras morir" % tipo)
	_exige(senal.size() == 1, "%s: la señal muerta no se emitió (%d veces)" % [tipo, senal.size()])
	if senal.size() == 1:
		_exige(str(senal[0][0]) == tipo, "%s: muerta emitió el tipo '%s'" % [tipo, senal[0][0]])
		_exige((senal[0][1] as Vector2).distance_to(n.global_position) < 1.0,
				"%s: muerta no emitió la posición" % tipo)
		_exige(bool(senal[0][2]) == bool(n.get("es_elite")), "%s: muerta emitió es_elite incoherente" % tipo)
	# Popup: al morir explota en daño pequeño en área (jugador cercano).
	if tipo == "popup":
		_exige(float(stub.get("dano_recibido")) - antes_dano >= 8.0, \
				"popup: la explosión no dañó al jugador cercano (daño %.1f)" % (float(stub.get("dano_recibido")) - antes_dano))
	# Flags de élite (minibosses de T7): vida x8, escala 1.5, restaurables.
	# Ransomware es élite por defecto: en él, aplicar_elite es idempotente.
	var n2: Node2D = pool.pedir()
	if n2 != null:
		n2.call("reset", Vector2(60.0, 40.0), stats.duplicate())
		var vida_antes := float(n2.get("vida"))
		if tipo == "ransomware":
			# Élite por defecto: vida x8 ya en el reset; aplicar_elite es idempotente.
			_exige(bool(n2.get("es_elite")), "ransomware: no es élite por defecto")
			_exige(is_equal_approx(vida_antes, 100.0 * mult_elite), \
				"ransomware: la vida de élite no es x%.0f (%.1f)" % [mult_elite, vida_antes])
			n2.call("aplicar_elite")
			_exige(is_equal_approx(float(n2.get("vida")), vida_antes), \
				"ransomware: aplicar_elite() no es idempotente (%.1f -> %.1f)" % [vida_antes, float(n2.get("vida"))])
		else:
			_exige(not bool(n2.get("es_elite")), "%s: salió élite sin pedirlo" % tipo)
			_exige(is_equal_approx(vida_antes, 100.0), "%s: vida tras reset != 100 (%.1f)" % [tipo, vida_antes])
			n2.call("aplicar_elite")
			_exige(bool(n2.get("es_elite")), "%s: aplicar_elite() no marcó es_elite" % tipo)
			_exige(is_equal_approx(float(n2.get("vida")), vida_antes * mult_elite), \
				"%s: élite no multiplicó la vida (%.1f -> %.1f, esperado x%.0f)" \
				% [tipo, vida_antes, float(n2.get("vida")), mult_elite])
		_exige(n2.scale == Vector2(1.5, 1.5), "%s: élite sin escala 1.5 (%s)" % [tipo, n2.scale])
		if tipo != "ransomware":
			# Reset sin élite restaura el estado normal (flags y escala).
			n2.call("reset", Vector2(60.0, 40.0), stats.duplicate())
			_exige(not bool(n2.get("es_elite")) and n2.scale == Vector2.ONE \
					and is_equal_approx(float(n2.get("vida")), 100.0), \
					"%s: reset no restauró el estado no élite" % tipo)
		grid.call("quitar", n2) # sin referencias colgantes en la rejilla
	# Ransomware: señal de bonus (cripto-bits/cofre para T7) al morir.
	if tipo == "ransomware":
		var n3: Node2D = pool.pedir()
		if n3 != null:
			n3.call("reset", Vector2(60.0, 60.0), stats.duplicate())
			_exige(n3.has_signal("bonus_soltado"), "ransomware sin señal bonus_soltado")
			var bonus: Array = []
			if n3.has_signal("bonus_soltado"):
				n3.connect("bonus_soltado", func(p: Vector2) -> void: bonus.append(p))
			n3.call("recibir_dano", 99999.0)
			_exige(bonus.size() == 1, "ransomware: bonus_soltado no se emitió al morir")
			grid.call("quitar", n3)
		pool.devolver(n3)
	grid.call("quitar", n)
	pool.queue_free()
	await process_frame

## Popup: aparece/desaparece cíclicamente (visible + en rejilla / fantasma +
## fuera de rejilla). Legibilidad (bugfix playtest2 S2): la fase oculta nunca
## es invisible — es un fantasma semitransparente (alfa <= 0.5).
func _comprobar_ciclo_popup(n: Node2D) -> void:
	var sprite: AnimatedSprite2D = n.get("_sprite")
	if sprite == null:
		return
	var grid: Node = n.get("_grid")
	Engine.time_scale = 30.0
	var visto := false
	var oculto := false
	for i in 40:
		await process_frame
		var en_grid: bool = grid != null and grid.consultar_circulo(n.global_position, 6.0).has(n)
		if sprite.visible and en_grid:
			visto = true
		if sprite.visible and not en_grid and sprite.modulate.a <= 0.5:
			oculto = true
	Engine.time_scale = 1.0
	_exige(visto and oculto, \
			"popup: no alternó aparición/desaparición (visto=%s, oculto=%s)" % [visto, oculto])

## Bug: zigzag errático — el camino recorrido debe ser más largo que la recta.
func _comprobar_zigzag_bug(n: Node2D, objetivo: Node2D) -> void:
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

## Jefe Kernel Corrupto: vida/señales para la barra (T7), fases por % de vida,
## proyectiles poolados (el pool no crece) y muerte con secuencia.
func _comprobar_fase3_jefe() -> void:
	if not ResourceLoader.exists("res://scenes/enemies/kernel_corrupto.tscn"):
		return # ya reportado como falta
	var escena = load("res://scenes/enemies/kernel_corrupto.tscn")
	var jefe: Node2D = escena.instantiate()
	root.add_child(jefe)
	await process_frame
	# Campos y señales para la barra de jefe (los provee T7).
	_exige(jefe.has_signal("vida_cambiada"), "jefe sin señal vida_cambiada")
	_exige(jefe.has_signal("fase_cambiada"), "jefe sin señal fase_cambiada")
	_exige(jefe.has_signal("jefe_muerto"), "jefe sin señal jefe_muerto")
	_exige(float(jefe.get("vida_max")) > 0.0, "jefe sin vida_max > 0")
	_exige(jefe.has_method("esta_muerto"), "jefe sin esta_muerto()")
	var mapa: Dictionary = jefe.get_script().get_script_constant_map()
	_exige(mapa.has("UMBRAL_FASE2") and mapa.has("UMBRAL_FASE3"), "jefe sin umbrales de fase (>= 2 fases)")
	if not mapa.has("UMBRAL_FASE2") or not mapa.has("UMBRAL_FASE3"):
		jefe.queue_free()
		await process_frame
		return
	# Pool propio de proyectiles (sin instantiate en caliente).
	var pool_proy = jefe.get_node_or_null("PoolProyectiles")
	_exige(pool_proy != null, "jefe sin nodo PoolProyectiles")
	if pool_proy == null:
		jefe.queue_free()
		await process_frame
		return
	var total_antes := int(pool_proy.get("total"))
	_exige(total_antes > 0, "PoolProyectiles del jefe vacío")
	var grid = load("res://scripts/systems/spatial_grid.gd").new()
	root.add_child(grid)
	var objetivo := Node2D.new()
	objetivo.global_position = Vector2(90.0, 200.0)
	root.add_child(objetivo)
	jefe.call("reset", Vector2(90.0, 60.0), {"grid": grid, "jugador": objetivo})
	_exige(int(jefe.get("fase")) == 1, "jefe: la fase inicial no es 1")
	# Fases por % de vida: daño simulado -> cambio de fase con señal.
	var fases: Array = []
	if jefe.has_signal("fase_cambiada"):
		jefe.connect("fase_cambiada", func(f: int) -> void: fases.append(f))
	var vm := float(jefe.get("vida_max"))
	var u2 := float(mapa["UMBRAL_FASE2"])
	var u3 := float(mapa["UMBRAL_FASE3"])
	jefe.call("recibir_dano", vm * (1.0 - u2) + 5.0)
	_exige(int(jefe.get("fase")) == 2, "jefe: no cambió a fase 2 al pasar del umbral %.2f" % u2)
	jefe.call("recibir_dano", vm * (u2 - u3) + 5.0)
	_exige(int(jefe.get("fase")) == 3, "jefe: no cambió a fase 3 al pasar del umbral %.2f" % u3)
	_exige(fases.size() == 2 and int(fases[0]) == 2 and int(fases[1]) == 3, \
			"jefe: fase_cambiada emitió %s (esperaba [2, 3])" % JSON.stringify(fases))
	# Ataques en fase 3: los proyectiles salen del pool interno y el pool no crece.
	var jefe_muerto: Array = []
	if jefe.has_signal("jefe_muerto"):
		jefe.connect("jefe_muerto", func(p: Vector2) -> void: jefe_muerto.append(p))
	var max_activos := 0
	Engine.time_scale = 40.0
	for i in 120:
		await process_frame
		max_activos = maxi(max_activos, int(pool_proy.get("activos")))
	Engine.time_scale = 1.0
	_exige(max_activos > 0, "jefe: no disparó proyectiles en fase 3")
	_exige(int(pool_proy.get("total")) == total_antes, \
			"el pool de proyectiles del jefe creció (%d != %d)" % [int(pool_proy.get("total")), total_antes])
	# Muerte con secuencia: señal jefe_muerto y estado muerto.
	jefe.call("recibir_dano", vm * 3.0)
	Engine.time_scale = 40.0
	for i in 60:
		await process_frame
		if not jefe_muerto.is_empty():
			break
	Engine.time_scale = 1.0
	_exige(not jefe_muerto.is_empty(), "jefe: no emitió jefe_muerto tras morir")
	_exige(bool(jefe.call("esta_muerto")), "jefe: esta_muerto() == false tras morir")
	_exige(int(pool_proy.get("total")) == total_antes, \
			"el pool de proyectiles del jefe cambió durante la muerte")
	grid.queue_free()
	objetivo.queue_free()
	jefe.queue_free()
	await process_frame

func _comprobar_fase3_t6() -> void:
	print("-- T6: enemigos, élites y jefe Kernel Corrupto (S1/S2/S9-parcial) --")
	_comprobar_fase3_archivos()
	await _comprobar_fase3_api()
	await _comprobar_fase3_jefe()

# --- Fase 3, T7: StageData, spawner por tabla, flujo y resultados (S6/S7/S8) --

const ETAPAS_RUTAS: Array[String] = [
	"res://resources/stages/placa_base.tres",
	"res://resources/stages/disco_duro.tres",
	"res://resources/stages/nube.tres",
	"res://resources/stages/placa_base_corrupta.tres",
	"res://resources/stages/nucleo.tres",
]

func _comprobar_fase3_t7() -> void:
	print("-- T7: StageData, spawner por tabla, flujo completo (S6/S7/S8) --")
	_comprobar_stage_data()
	await _comprobar_spawner_tabla()
	await _comprobar_flujo_ui()
	_comprobar_save_progreso()
	await _comprobar_barra_jefe()

## (S6) Los 5 .tres de etapa: StageData válido, tramos que cubren la duración,
## roster sólo con tipos existentes y jefe Kernel Corrupto en núcleo.
func _comprobar_stage_data() -> void:
	var sd_script = null
	if FileAccess.file_exists("res://scripts/systems/stage_data.gd"):
		sd_script = load("res://scripts/systems/stage_data.gd")
	_exige(sd_script != null, "falta scripts/systems/stage_data.gd (class_name StageData)")
	if sd_script != null:
		var proto: Resource = sd_script.new()
		_exige(proto is Resource, "StageData no extiende Resource")
	var claves_nombres: Array[String] = []
	for ruta in ETAPAS_RUTAS:
		_exige(FileAccess.file_exists(ruta.replace("res://", "res://")), "falta " + ruta)
		var sd = null
		if ResourceLoader.exists(ruta):
			sd = load(ruta)
		_exige(sd != null, "no se pudo cargar " + ruta)
		if sd == null:
			continue
		if sd_script != null:
			_exige(sd.get_script() == sd_script, ruta + " no usa el script StageData")
		var nombre := str(sd.get("nombre_clave"))
		_exige(nombre != "", ruta + ": nombre_clave vacío")
		if nombre != "":
			claves_nombres.append(nombre)
		var dur := float(sd.get("duracion_segundos"))
		_exige(dur >= 480.0 and dur <= 600.0, "%s: duracion_segundos %f fuera de 480-600" % [ruta, dur])
		var tileset := str(sd.get("ruta_tileset"))
		_exige(tileset != "" and FileAccess.file_exists(tileset), "%s: ruta_tileset inexistente (%s)" % [ruta, tileset])
		# Tramos: no vacíos, crecientes, con roster/densidad/intervalo válidos.
		var tramos: Array = sd.get("tramos")
		_exige(tramos.size() >= 3, "%s: menos de 3 tramos (%d)" % [ruta, tramos.size()])
		if tramos.is_empty():
			continue
		var prev := -1
		for t in tramos:
			var m := int(t.get("minuto_desde", -1))
			_exige(m > prev, "%s: minuto_desde no creciente" % ruta)
			prev = m
			var roster: Array = t.get("roster", [])
			_exige(not roster.is_empty(), "%s: tramo %d sin roster" % [ruta, m])
			for r in roster:
				_exige(TODOS_ENEMIGOS_FASE3.has(str(r.get("tipo", ""))), \
						"%s: tipo %s fuera del catálogo de enemigos" % [ruta, str(r.get("tipo", ""))])
				_exige(float(r.get("peso", 0.0)) > 0.0, "%s: peso <= 0 en el roster" % ruta)
				_exige(int(r.get("cantidad_lote", 0)) >= 1, "%s: cantidad_lote < 1 en el roster" % ruta)
				_exige(typeof(r.get("elite", false)) == TYPE_BOOL, "%s: elite no es bool en el roster" % ruta)
			_exige(float(t.get("densidad_min", 0.0)) > 0.0, "%s: densidad_min <= 0" % ruta)
			_exige(float(t.get("intervalo_spawn", 0.0)) > 0.0, "%s: intervalo_spawn <= 0" % ruta)
			_exige(t.get("eventos", null) is Array, "%s: eventos no es Array" % ruta)
			var mb = t.get("miniboss", null)
			if mb != null:
				_exige(mb is Dictionary and not (mb as Dictionary).is_empty(), "%s: miniboss mal formado" % ruta)
				if mb is Dictionary:
					_exige(TODOS_ENEMIGOS_FASE3.has(str(mb.get("tipo", ""))), \
							"%s: miniboss con tipo %s inválido" % [ruta, str(mb.get("tipo", ""))])
		# Cobertura de la duración: el primer tramo empieza en 0 y el último
		# arranca antes de que termine la etapa.
		_exige(int(tramos[0].get("minuto_desde", -1)) == 0, "%s: el primer tramo no empieza en el minuto 0" % ruta)
		_exige(float(tramos[tramos.size() - 1].get("minuto_desde", 0.0)) * 60.0 < dur, \
				"%s: los tramos no cubren la duración (%.0f s)" % [ruta, dur])
		# Jefe: sólo el núcleo (Kernel Corrupto al final).
		var jefe = sd.get("jefe")
		if jefe == null:
			jefe = {}
		var es_nucleo := ruta.ends_with("nucleo.tres")
		if es_nucleo:
			_exige(not jefe.is_empty(), "nucleo: falta el jefe programado")
			_exige(str(jefe.get("escena", "")) == "res://scenes/enemies/kernel_corrupto.tscn", \
					"nucleo: el jefe no es kernel_corrupto (%s)" % str(jefe.get("escena", "")))
			var mmin := float(jefe.get("minuto", 0.0))
			_exige(mmin > 0.0 and mmin * 60.0 < dur, "nucleo: minuto del jefe fuera de la duración")
		else:
			_exige(jefe.is_empty(), "%s: sólo el núcleo debe tener jefe" % ruta)
		# Validación propia del recurso.
		if sd.has_method("validar"):
			var problemas: Array = sd.call("validar")
			_exige(problemas.is_empty(), "%s: validar() reportó %s" % [ruta, JSON.stringify(problemas)])
		else:
			_exige(false, ruta + ": StageData sin validar()")
	# Nombres de etapa con clave tr() resuelta en es y en.
	for nombre in claves_nombres:
		TranslationServer.set_locale("es")
		_exige(tr(nombre) != nombre and tr(nombre) != "", "falta traducción es de " + nombre)
		TranslationServer.set_locale("en")
		_exige(tr(nombre) != nombre and tr(nombre) != "", "falta traducción en de " + nombre)
	TranslationServer.set_locale("es")

## (S7) El spawner respeta la tabla: semilla fija, tramo por minuto, roster con
## pesos, miniboss programado y densidad mínima; el pool cubre los 6 tipos y
## no crece.
func _comprobar_spawner_tabla() -> void:
	var ruta_spawner := "res://scripts/systems/spawner.gd"
	var ruta_pools := "res://scripts/systems/pools_enemigos.gd"
	_exige(FileAccess.file_exists("res://" + ruta_pools.trim_prefix("res://")), "falta " + ruta_pools)
	if not (ResourceLoader.exists(ruta_spawner) and ResourceLoader.exists(ruta_pools)):
		return # ya reportado como falta
	_gs.call("set_state", 0) # MENU: el arnés controla el estado a mano
	var pools = load(ruta_pools).new()
	root.add_child(pools)
	await process_frame
	var tipos: Array = pools.call("tipos") if pools.has_method("tipos") else []
	for e in TODOS_ENEMIGOS_FASE3:
		_exige(tipos.has(e), "el pool de enemigos no cubre el tipo %s" % e)
	var grid = load("res://scripts/systems/spatial_grid.gd").new()
	root.add_child(grid)
	var jugador := Node2D.new()
	jugador.global_position = Vector2(90.0, 160.0)
	root.add_child(jugador)
	var spawner = load(ruta_spawner).new()
	root.add_child(spawner)
	await process_frame
	_exige(spawner.has_method("establecer_etapa"), "el spawner no tiene establecer_etapa(stage)")
	_exige(spawner.has_method("tipos_spawnidos"), "el spawner no expone tipos_spawnidos() (depuración/comprobación)")
	if not spawner.has_method("establecer_etapa"):
		for n in [spawner, pools, grid, jugador]:
			n.queue_free()
		await process_frame
		return
	spawner.call("configurar", pools, grid, jugador)
	var stage = load(ETAPAS_RUTAS[0])
	spawner.call("establecer_etapa", stage)
	_gs.call("nueva_partida", 4242)
	spawner.call("sembrar", 777) # semilla fija del arnés: simulación determinista
	var mini: Array = []
	if spawner.has_signal("miniboss_spawn"):
		spawner.connect("miniboss_spawn", func(n: Node) -> void: mini.append(n))
	var delta := 1.0 / 30.0
	# (a) Primer minuto de placa_base: sólo gusanos (roster del tramo 0).
	for i in range(int(60.0 / delta)):
		_gs.set("tiempo", float(i) * delta)
		spawner.call("_process", delta)
	var vistos := {}
	for t in spawner.call("tipos_spawnidos"):
		vistos[str(t)] = true
	_exige(not vistos.is_empty(), "el spawner no spawnió nada en el primer minuto")
	for t in vistos:
		_exige(t == "gusano", "el tramo 0 de placa_base spawnió %s (esperaba sólo gusano)" % t)
	# (b) Miniboss programado: ransomware élite en el minuto 4.
	var spawnado_mb := false
	_gs.set("tiempo", 4.0 * 60.0 + 0.5)
	for i in 30:
		spawner.call("_process", delta)
		if not mini.is_empty():
			spawnado_mb = true
			break
	_exige(spawnado_mb, "el spawner no spawnó el miniboss (ransomware) en el minuto 4")
	if not mini.is_empty():
		_exige(str(mini[0].get("tipo")) == "ransomware", "miniboss inesperado: %s" % str(mini[0].get("tipo")))
		_exige(bool(mini[0].get("es_elite")), "el miniboss no es élite")
	# (c) Resto de la etapa: densidad mínima, roster completo y sin tipos ajenos.
	# (El ransomware del miniboss también es esperado: no está en ningún roster.)
	var union := {}
	for t in stage.get("tramos"):
		for r in t.get("roster", []):
			union[str(r.get("tipo"))] = true
		var mb_esperado = t.get("miniboss", null)
		if mb_esperado != null:
			union[str(mb_esperado.get("tipo"))] = true
	for i in range(int((480.0 - 241.0) / delta)):
		_gs.set("tiempo", 241.0 + float(i) * delta)
		spawner.call("_process", delta)
	for t in spawner.call("tipos_spawnidos"):
		_exige(union.has(str(t)), "el spawner spawnió %s fuera de la tabla de placa_base" % str(t))
		vistos[str(t)] = true
	for e in union:
		_exige(vistos.has(e), "el tipo %s de la tabla nunca apareció en 480 s" % e)
	var activos := int(pools.get("activos"))
	var total_pool := int(pools.get("total"))
	_exige(activos > 0 and activos <= total_pool, "población fuera de rango (%d/%d)" % [activos, total_pool])
	_exige(activos >= 30, "la densidad mínima no se respetó (activos %d al final)" % activos)
	# (d) Jefe programado: núcleo, Kernel Corrupto en el minuto 7.
	spawner.call("establecer_etapa", load(ETAPAS_RUTAS[4]))
	var jefes: Array = []
	if spawner.has_signal("jefe_spawn"):
		spawner.connect("jefe_spawn", func(n: Node) -> void: jefes.append(n))
	_gs.set("tiempo", 6.0 * 60.0)
	for i in 30:
		spawner.call("_process", delta)
	_exige(jefes.is_empty(), "el jefe apareció antes de su minuto programado")
	_gs.set("tiempo", 7.0 * 60.0 + 0.5)
	for i in 30:
		spawner.call("_process", delta)
		if not jefes.is_empty():
			break
	_exige(not jefes.is_empty(), "el jefe Kernel Corrupto no apareció en el minuto 7 de núcleo")
	if not jefes.is_empty():
		_exige(float(jefes[0].get("vida_max")) > 0.0, "el jefe spawnido no tiene vida_max")
		jefes[0].queue_free()
	# Limpieza del arnés.
	_gs.call("set_state", 0)
	for n in [spawner, pools, grid, jugador]:
		n.queue_free()
	await process_frame

## (S8) Flujo headless: menú → selección → partida → resultados, instanciables
## y navegables por señal; main.tscn arranca con menú salvo gancho de pruebas.
func _comprobar_flujo_ui() -> void:
	for r in ["scenes/ui/menu.tscn", "scenes/ui/seleccion_etapa.tscn", "scenes/ui/resultados.tscn",
			"scripts/ui/menu.gd", "scripts/ui/seleccion_etapa.gd", "scripts/ui/resultados.gd"]:
		_exige(ResourceLoader.exists("res://" + r), "falta " + r)
	if not ResourceLoader.exists("res://scenes/ui/menu.tscn"):
		return # ya reportado como falta
	# (a) Menú: señales + botones (no se pulsa Salir: cerraría el proceso).
	var menu = load("res://scenes/ui/menu.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	for s in ["jugar_solicitado", "opciones_solicitado", "salir_solicitado"]:
		_exige(menu.has_signal(s), "menu sin señal %s" % s)
	var jugadas: Array = []
	menu.connect("jugar_solicitado", func() -> void: jugadas.append(true))
	var boton_jugar: Button = menu.get_node_or_null("%BotonJugar") as Button
	_exige(boton_jugar is Button, "menu sin %BotonJugar")
	if boton_jugar is Button:
		boton_jugar.emit_signal("pressed")
		_exige(jugadas.size() == 1, "menú: Jugar no emitió jugar_solicitado")
	var opts: Array = []
	menu.connect("opciones_solicitado", func() -> void: opts.append(true))
	var boton_opts: Button = menu.get_node_or_null("%BotonOpciones") as Button
	if boton_opts is Button:
		boton_opts.emit_signal("pressed")
		_exige(opts.size() == 1, "menú: Opciones no emitió opciones_solicitado")
	menu.queue_free()
	await process_frame
	# (b) Selección de etapa: 5 tarjetas, bloqueo progresivo por SaveManager.
	if ResourceLoader.exists("res://scenes/ui/seleccion_etapa.tscn"):
		var sm: Node = root.get_node_or_null("SaveManager")
		_exige(sm != null, "autoload SaveManager no accesible")
		var save_snapshot: Dictionary = sm.get("data").duplicate(true)
		sm.get("data")["etapa_desbloqueada"] = [true, false, false, false, false]
		sm.get("data")["mejor_resultado"] = [[], [], [], [], []]
		var sel = load("res://scenes/ui/seleccion_etapa.tscn").instantiate()
		root.add_child(sel)
		await process_frame
		_exige(sel.has_signal("etapa_elegida"), "selección sin señal etapa_elegida")
		_exige(sel.has_signal("volver_solicitado"), "selección sin señal volver_solicitado")
		var elegidas: Array = []
		sel.connect("etapa_elegida", func(i: int) -> void: elegidas.append(i))
		var contenedor: Node = sel.get_node_or_null("%Tarjetas")
		_exige(contenedor != null, "selección sin %Tarjetas")
		if contenedor != null:
			_exige(contenedor.get_child_count() == 5, "la selección no muestra 5 tarjetas (%d)" % contenedor.get_child_count())
			var c0: Button = contenedor.get_child(0) as Button
			var c1: Button = contenedor.get_child(1) as Button
			_exige(c0 != null and not c0.disabled, "la etapa 1 debería estar desbloqueada por defecto")
			_exige(c1 != null and c1.disabled, "la etapa 2 no debería estar bloqueada por defecto")
			if c1 != null:
				c1.emit_signal("pressed")
				_exige(elegidas.is_empty(), "una tarjeta bloqueada emitió etapa_elegida")
			if c0 != null:
				c0.emit_signal("pressed")
				_exige(elegidas.size() == 1 and int(elegidas[0]) == 0, \
						"la tarjeta desbloqueada no emitió etapa_elegida(0) (%s)" % JSON.stringify(elegidas))
		# Mejor resultado visible en la tarjeta.
		sm.call("registrar_resultado", 0, {"bajas": 12, "tiempo_seg": 100.0, "nivel": 3, "victoria": true, "cripto": 5})
		var sel2 = load("res://scenes/ui/seleccion_etapa.tscn").instantiate()
		root.add_child(sel2)
		await process_frame
		var cont2: Node = sel2.get_node_or_null("%Tarjetas")
		if cont2 != null and cont2.get_child_count() >= 1:
			var texto: String = (cont2.get_child(0) as Button).text
			_exige(texto.contains("12"), "la tarjeta no muestra el mejor resultado (%s)" % texto)
		sel.queue_free()
		sel2.queue_free()
		sm.set("data", save_snapshot)
		sm.call("save_data")
		await process_frame
	# (c) Resultados: estadísticas y botones por señal.
	if ResourceLoader.exists("res://scenes/ui/resultados.tscn"):
		var res = load("res://scenes/ui/resultados.tscn").instantiate()
		root.add_child(res)
		await process_frame
		for s in ["siguiente_solicitado", "reintentar_solicitado", "menu_solicitado"]:
			_exige(res.has_signal(s), "resultados sin señal %s" % s)
		_exige(res.has_method("configurar"), "resultados sin configurar(datos)")
		res.call("configurar", {"gano": true, "etapa": 0, "tiempo": 245.0, "bajas": 42,
				"nivel": 6, "cripto": 120, "hay_siguiente": true})
		var bajas_lbl: Label = res.get_node_or_null("%EtiquetaBajas")
		_exige(bajas_lbl != null and str(bajas_lbl.text).contains("42"), \
				"resultados: las bajas no se muestran (%s)" % (bajas_lbl.text if bajas_lbl != null else "sin nodo"))
		var sig_ui: Array = []
		res.connect("reintentar_solicitado", func() -> void: sig_ui.append("r"))
		res.connect("menu_solicitado", func() -> void: sig_ui.append("m"))
		var br: Button = res.get_node_or_null("%BotonReintentar")
		var bm: Button = res.get_node_or_null("%BotonMenu")
		if br is Button:
			br.emit_signal("pressed")
		if bm is Button:
			bm.emit_signal("pressed")
		_exige(sig_ui.size() == 2 and sig_ui[0] == "r" and sig_ui[1] == "m", \
				"resultados: los botones no emitieron sus señales (%s)" % JSON.stringify(sig_ui))
		# Sin etapa siguiente (última etapa): el botón no debe quedar accionable.
		res.call("configurar", {"gano": true, "etapa": 4, "tiempo": 300.0, "bajas": 50,
				"nivel": 7, "cripto": 200, "hay_siguiente": false})
		var bs: Button = res.get_node_or_null("%BotonSiguiente")
		_exige(bs != null and (not bs.visible or bs.disabled), \
				"sin etapa siguiente, el botón Siguiente no debe quedar accionable")
		res.queue_free()
		await process_frame
	# (d) main.tscn como entrada: sin omitir_menu muestra el menú y elegir_etapa
	# inicia la partida con su StageData.
	_gs.call("set_state", 0)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	_exige(int(_gs.get("state")) == 0, "main sin omitir_menu debería quedar en el menú (MENU)")
	var flujo: Node = main.get_node_or_null("Flujo")
	_exige(flujo != null and flujo.get_child_count() > 0, "main sin la capa Flujo con el menú cargado")
	_exige(main.has_method("elegir_etapa"), "main sin elegir_etapa(indice)")
	main.call("elegir_etapa", 0)
	await process_frame
	_exige(bool(_gs.call("jugando")), "elegir_etapa(0) no inició la partida")
	var spawner_main: Node = main.get_node_or_null("Spawner")
	if spawner_main != null:
		var etapa_activa = spawner_main.get("etapa")
		_exige(etapa_activa != null, "el spawner de la partida no recibió su StageData")
		if etapa_activa != null:
			_exige(str(etapa_activa.get("nombre_clave")) == "ETAPA_PLACA_BASE", \
					"la etapa activa no es placa_base (%s)" % str(etapa_activa.get("nombre_clave")))
	main.queue_free()
	await process_frame

## (S8) Progreso persistente: cripto-bits, desbloqueo progresivo y mejor
## resultado sobreviven a save/load en user:// (con restauración del estado).
func _comprobar_save_progreso() -> void:
	var sm: Node = root.get_node_or_null("SaveManager")
	_exige(sm != null, "autoload SaveManager no accesible")
	for m in ["get_cripto_bits", "sumar_cripto_bits", "etapa_desbloqueada", "desbloquear_etapa",
			"obtener_mejor_resultado", "registrar_resultado"]:
		_exige(sm.has_method(m), "SaveManager sin %s()" % m)
		if not sm.has_method(m):
			return
	var snapshot: Dictionary = sm.get("data").duplicate(true)
	# Cripto-bits: acumula y persiste.
	var antes: int = int(sm.call("get_cripto_bits"))
	sm.call("sumar_cripto_bits", 37)
	_exige(int(sm.call("get_cripto_bits")) == antes + 37, "cripto-bits: la suma no quedó en memoria")
	sm.call("save_data")
	sm.call("load_data")
	_exige(int(sm.call("get_cripto_bits")) == antes + 37, "cripto-bits: no persistió en user://")
	# Desbloqueo progresivo.
	sm.get("data")["etapa_desbloqueada"] = [true, false, false, false, false]
	sm.call("desbloquear_etapa", 2)
	_exige(bool(sm.call("etapa_desbloqueada", 2)), "el desbloqueo de etapa no quedó en memoria")
	sm.call("save_data")
	sm.call("load_data")
	_exige(bool(sm.call("etapa_desbloqueada", 2)), "el desbloqueo de etapa no persistió")
	_exige(not bool(sm.call("etapa_desbloqueada", 3)), "se desbloqueó una etapa vecina por error")
	# Mejor resultado: conserva el mejor de cada etapa.
	sm.get("data")["mejor_resultado"] = [[], [], [], [], []]
	sm.call("registrar_resultado", 0, {"bajas": 10, "tiempo_seg": 100.0, "nivel": 3, "victoria": true, "cripto": 5})
	sm.call("registrar_resultado", 0, {"bajas": 5, "tiempo_seg": 50.0, "nivel": 2, "victoria": false, "cripto": 1})
	var mejor: Array = sm.call("obtener_mejor_resultado", 0)
	_exige(mejor.size() >= 4 and int(mejor[0]) == 10, "mejor resultado: no conservó el mejor (%s)" % JSON.stringify(mejor))
	sm.call("registrar_resultado", 0, {"bajas": 20, "tiempo_seg": 90.0, "nivel": 4, "victoria": true, "cripto": 9})
	mejor = sm.call("obtener_mejor_resultado", 0)
	_exige(mejor.size() >= 4 and int(mejor[0]) == 20, "mejor resultado: no actualizó con uno mejor (%s)" % JSON.stringify(mejor))
	# Restauración del estado original.
	sm.set("data", snapshot)
	sm.call("save_data")

## (S8) La barra de jefe del HUD refleja la vida del jefe (daño simulado) y el
## rótulo de élite aparece en los minibosses.
func _comprobar_barra_jefe() -> void:
	if not ResourceLoader.exists("res://scenes/enemies/kernel_corrupto.tscn"):
		return # ya reportado como falta
	_exige(ResourceLoader.exists("res://scenes/hud.tscn"), "falta scenes/hud.tscn")
	var jefe: Node2D = load("res://scenes/enemies/kernel_corrupto.tscn").instantiate()
	root.add_child(jefe)
	await process_frame
	var grid = load("res://scripts/systems/spatial_grid.gd").new()
	root.add_child(grid)
	var objetivo := Node2D.new()
	objetivo.global_position = Vector2(90.0, 200.0)
	root.add_child(objetivo)
	jefe.call("reset", Vector2(90.0, 60.0), {"grid": grid, "jugador": objetivo})
	var hud = load("res://scenes/hud.tscn").instantiate()
	root.add_child(hud)
	await process_frame
	_exige(hud.has_method("mostrar_boss") and hud.has_method("ocultar_boss"), \
			"el HUD no tiene mostrar_boss()/ocultar_boss()")
	if not (hud.has_method("mostrar_boss") and hud.has_method("ocultar_boss")):
		for n in [hud, jefe, grid, objetivo]:
			n.queue_free()
		await process_frame
		return
	hud.call("mostrar_boss", tr("JEFE_KERNEL_CORRUPTO"), jefe)
	var barra: ProgressBar = hud.get_node_or_null("%BarraBoss")
	_exige(barra != null and barra.is_visible_in_tree(), "la barra de jefe no se mostró")
	if barra != null:
		_exige(is_equal_approx(barra.value, 100.0), "la barra de jefe no arrancó en 100 (%.1f)" % barra.value)
		jefe.call("recibir_dano", float(jefe.get("vida_max")) * 0.5)
		_exige(absf(barra.value - 50.0) < 1.0, "la barra de jefe no refleja el daño (%.1f)" % barra.value)
	# Rótulo de élite para minibosses (enemigo normal con elite=true).
	var gusano: Node2D = load("res://scenes/gusano.tscn").instantiate()
	root.add_child(gusano)
	await process_frame
	gusano.call("reset", Vector2(50.0, 50.0), {"vida": 20.0, "velocidad": 40.0,
			"dano_contacto": 10.0, "grid": grid, "jugador": objetivo, "elite": true})
	hud.call("mostrar_boss", tr("ENEMIGO_GUSANO"), gusano)
	await process_frame
	var etiq: Label = hud.get_node_or_null("%EtiquetaBoss")
	_exige(etiq != null and str(etiq.text).contains(tr("ENEMIGO_ELITE")), \
			"sin rótulo de élite para el miniboss (%s)" % (etiq.text if etiq != null else "sin nodo"))
	# El jefe muere -> señal jefe_muerto y la barra se oculta.
	var oculto := [false]
	jefe.connect("jefe_muerto", func(_p: Vector2) -> void:
			hud.call("ocultar_boss")
			oculto[0] = true)
	jefe.call("recibir_dano", float(jefe.get("vida_max")) * 3.0)
	Engine.time_scale = 40.0
	for i in 150:
		await process_frame
		if oculto[0]:
			break
	Engine.time_scale = 1.0
	_exige(oculto[0], "el jefe no emitió jefe_muerto tras morir")
	if barra != null:
		_exige(not barra.is_visible_in_tree(), "la barra de jefe quedó visible tras la muerte")
	for n in [hud, jefe, gusano, grid, objetivo]:
		n.queue_free()
	await process_frame

# --- Fase 3, T8: eventos, objetos, infección y rendimiento (S3/S4/S5/S10) ----

const EVENTOS_T8: Array[String] = ["pantallazo_azul", "lluvia_popups", "sobrecarga"]
const RUTAS_EVENTOS_T8: Array[String] = [
	"res://scripts/events/evento_base.gd",
	"res://scripts/events/pantallazo_azul.gd",
	"res://scripts/events/lluvia_popups.gd",
	"res://scripts/events/sobrecarga.gd",
]

func _comprobar_fase3_t8() -> void:
	print("-- T8: eventos, objetos, infección y rendimiento (S3/S4/S5/S10) --")
	_comprobar_t8_estaticos()
	await _comprobar_eventos_t8()
	await _comprobar_objetos_t8()
	await _comprobar_infeccion_t8()
	await _comprobar_densidad_t8()
	await _simular_nucleo()

## ¿El script de `ruta` declara el método `metodo`? (sin instanciar)
func _script_tiene_metodo(ruta: String, metodo: String) -> bool:
	if not FileAccess.file_exists(ruta):
		return false
	var s = load(ruta)
	if s == null:
		return false
	for m in s.get_script_method_list():
		if str(m.get("name")) == metodo:
			return true
	return false

## Estáticos: scripts, artefacto basura borrado, tablas de eventos, sfx,
## sprites y textos de T8.
func _comprobar_t8_estaticos() -> void:
	for r in RUTAS_EVENTOS_T8:
		_exige(FileAccess.file_exists(r), "falta " + r)
	_exige(FileAccess.file_exists("res://scripts/systems/objetos.gd"), "falta scripts/systems/objetos.gd")
	# Artefacto basura de T7 (nombre equivocado; ningún código lo carga).
	_exige(not FileAccess.file_exists("res://resources/stages/placa_corrupta.tres"),
			"resources/stages/placa_corrupta.tres no debe existir (artefacto de T7)")
	# Cada etapa programa al menos un evento y sólo con claves válidas.
	for ruta in ETAPAS_RUTAS:
		if not ResourceLoader.exists(ruta):
			continue
		var sd = load(ruta)
		var con_eventos := false
		for t in sd.get("tramos"):
			var claves_tramo: Array = t.get("eventos", [])
			for clave in claves_tramo:
				_exige(EVENTOS_T8.has(str(clave)), "%s: clave de evento inválida %s" % [ruta, str(clave)])
			if not claves_tramo.is_empty():
				con_eventos = true
		_exige(con_eventos, "%s: ningún tramo programa eventos" % ruta)
	# API común de los eventos (nivel de script): iniciar(duracion).
	for r in RUTAS_EVENTOS_T8:
		_exige(_script_tiene_metodo(r, "iniciar"), r + " sin iniciar(duracion)")
	# Los pools exponen los enemigos activos (Pantallazo los congela).
	_exige(_script_tiene_metodo("res://scripts/systems/pool_nodos.gd", "nodos_en_uso"),
			"PoolNodos sin nodos_en_uso()")
	_exige(_script_tiene_metodo("res://scripts/systems/pools_enemigos.gd", "enemigos_activos"),
			"PoolsEnemigos sin enemigos_activos()")
	# El jugador se cura (objeto Backup).
	_exige(_script_tiene_metodo("res://scripts/player/player.gd", "curar"), "player.gd sin curar(cantidad)")
	# GameState: medidor de infección con reset por etapa.
	_exige(_gs != null and _gs.get("infeccion") != null, "GameState sin campo infeccion")
	_exige(_script_tiene_metodo("res://scripts/autoload/game_state.gd", "sumar_infeccion"),
			"GameState sin sumar_infeccion(cantidad)")
	_exige(_script_tiene_metodo("res://scripts/autoload/game_state.gd", "reducir_infeccion"),
			"GameState sin reducir_infeccion(cantidad)")
	# main.tscn aloja el nodo de objetos.
	var main_txt := FileAccess.get_file_as_string("res://scenes/main.tscn")
	_exige(main_txt.contains("Objetos"), "main.tscn sin nodo Objetos")
	# Sfx placeholder nuevos (T8).
	for n in ["evento_aviso", "backup", "defrag", "formatear", "infeccion"]:
		_exige(_hay_audio("sfx", n + "_1"), "falta sfx " + n + "_1")
		_exige(_hay_audio("sfx", n + "_2"), "falta sfx " + n + "_2")
	# Sprites de los objetos y icono de infección.
	for r in ["sprites/item_backup.png", "sprites/item_defrag.png", "sprites/item_formatear.png"]:
		_exige(FileAccess.file_exists("res://assets/" + r), "falta assets/" + r)
	_exige(FileAccess.file_exists("res://assets/sprites/icono_infeccion.png"), "falta assets/sprites/icono_infeccion.png")
	# Textos es/en (avisos de evento, objetos e infección).
	var claves := ["EVENTO_PANTALLAZO_AZUL", "EVENTO_LLUVIA_POPUPS", "EVENTO_SOBRECARGA", \
			"OBJETO_BACKUP", "OBJETO_DEFRAG", "OBJETO_FORMATEAR", "HUD_INFECCION"]
	TranslationServer.set_locale("es")
	for c in claves:
		_exige(tr(c) != c and tr(c) != "", "falta traducción es de " + c)
	TranslationServer.set_locale("en")
	for c in claves:
		_exige(tr(c) != c and tr(c) != "", "falta traducción en de " + c)
	TranslationServer.set_locale("es")

## (S3) API común de los eventos de forma aislada: iniciar(fin), activo y
## señal finalizado (una sola vez al expirar).
func _comprobar_eventos_api() -> void:
	for clave in EVENTOS_T8:
		var ruta := "res://scripts/events/%s.gd" % clave
		if not FileAccess.file_exists(ruta):
			continue # ya reportado como falta
		var e = load(ruta).new()
		# Sin agregar al árbol: la cuenta atrás se conduce a mano para que el
		# motor no se mezcle con la comprobación.
		_exige(e.has_method("iniciar"), "%s sin iniciar(duracion)" % clave)
		_exige(e.has_signal("finalizado"), "%s sin señal finalizado" % clave)
		var fin: Array = []
		e.connect("finalizado", func(c: String) -> void: fin.append(c))
		if e.has_method("configurar"):
			e.call("configurar", null) # sin dependencias: el evento no spawnea
		var dur := float(e.get("duracion"))
		_exige(dur > 0.0, "%s sin duracion > 0" % clave)
		e.call("iniciar", dur)
		_exige(bool(e.get("activo")), "%s: activo == false tras iniciar()" % clave)
		e.call("_process", dur + 0.5)
		_exige(not bool(e.get("activo")), "%s: activo == true tras expirar" % clave)
		_exige(fin.size() == 1 and str(fin[0]) == clave, \
				"%s: finalizado no se emitió una sola vez (%s)" % [clave, JSON.stringify(fin)])
		e.queue_free()

## (S3) Integración: el spawner dispara los eventos de la tabla de la etapa
## activa (semilla fija), con aviso, efecto reversible (Pantallazo congela y
## reduce spawns) y oleadas de Lluvia/Sobrecarga.
func _comprobar_eventos_t8() -> void:
	print("-- T8: eventos guionizados (S3) --")
	_comprobar_eventos_api()
	var ruta_spawner := "res://scripts/systems/spawner.gd"
	var ruta_pools := "res://scripts/systems/pools_enemigos.gd"
	var ruta_stage := "res://scripts/systems/stage_data.gd"
	if not (ResourceLoader.exists(ruta_spawner) and ResourceLoader.exists(ruta_pools) \
			and ResourceLoader.exists(ruta_stage)):
		return # ya reportado como falta
	var sd_script = load(ruta_stage)
	# Etapa de prueba: roster sólo gusanos (todo lo demás viene de eventos),
	# densidad baja y los 3 eventos programados en el tramo 0.
	var stage = sd_script.new()
	stage.set("nombre_clave", "ETAPA_PLACA_BASE")
	stage.set("ruta_tileset", "res://assets/tilesets/placa_base.png")
	stage.set("duracion_segundos", 540.0)
	stage.set("tramos", [{
		"minuto_desde": 0,
		"roster": [{"tipo": "gusano", "peso": 10.0, "cantidad_lote": 1, "elite": false}],
		"densidad_min": 6.0,
		"intervalo_spawn": 1.0,
		"eventos": ["pantallazo_azul", "lluvia_popups", "sobrecarga"],
	}])
	_gs.call("set_state", 0)
	var pools = load(ruta_pools).new()
	root.add_child(pools)
	var grid = load("res://scripts/systems/spatial_grid.gd").new()
	root.add_child(grid)
	var jugador := Node2D.new()
	jugador.global_position = Vector2(90.0, 160.0)
	root.add_child(jugador)
	var spawner = load(ruta_spawner).new()
	root.add_child(spawner)
	await process_frame
	if not spawner.has_method("establecer_etapa"):
		for n in [spawner, pools, grid, jugador]:
			n.queue_free()
		await process_frame
		return
	spawner.call("configurar", pools, grid, jugador)
	spawner.call("establecer_etapa", stage)
	_gs.call("nueva_partida", 999)
	spawner.call("sembrar", 4242)
	var avisos: Array = []
	if spawner.has_signal("evento_aviso"):
		spawner.connect("evento_aviso", func(c: String) -> void: avisos.append(c))
	var finalizados: Array = []
	for clave in EVENTOS_T8:
		var nodo_evento: Node = spawner.get_node_or_null("Eventos/" + clave)
		if nodo_evento != null and nodo_evento.has_signal("finalizado"):
			nodo_evento.connect("finalizado", func(c: String) -> void: finalizados.append(c))
	# Observación del congelamiento (Pantallazo) y de su reversibilidad.
	var congelado_observado := false
	var modificador_observado := 0.0
	var muestra_congelada: Node2D = null
	var t_verificacion := -1.0
	var reversible_ok := true
	Engine.time_scale = 30.0
	var t0 := Time.get_ticks_msec()
	while float(_gs.get("tiempo")) < 200.0:
		if (Time.get_ticks_msec() - t0) / 1000.0 > 30.0:
			fallos.append("la simulación de eventos no llegó a 200 s de juego en 30 s reales")
			break
		var pantallazo: Node = spawner.get_node_or_null("Eventos/pantallazo_azul")
		if pantallazo != null and bool(pantallazo.get("activo")):
			modificador_observado = maxf(modificador_observado, float(pantallazo.get("modificador_spawn")))
			if not congelado_observado and pools.has_method("enemigos_activos"):
				for e in pools.call("enemigos_activos"):
					if float(e.get("_aturdir")) > 0.0:
						congelado_observado = true
						muestra_congelada = e
						break
			if t_verificacion < 0.0:
				# El congelamiento dura 2 s: se comprueba 3.5 s después de
				# verlo activo (ya expirado y reversible).
				t_verificacion = float(_gs.get("tiempo")) + 3.5
		elif t_verificacion > 0.0 and float(_gs.get("tiempo")) >= t_verificacion:
			if muestra_congelada != null and is_instance_valid(muestra_congelada):
				reversible_ok = float(muestra_congelada.get("_aturdir")) <= 0.0
			t_verificacion = -2.0 # ya verificado
		await process_frame
	Engine.time_scale = 1.0
	var tipos: Dictionary = spawner.call("tipos_spawnidos")
	for clave in EVENTOS_T8:
		_exige(avisos.has(clave), "el evento %s no se disparó en 200 s (avisos: %s)" % [clave, JSON.stringify(avisos)])
		_exige(finalizados.has(clave), "el evento %s no finalizó (señal finalizado)" % clave)
	# El roster de la etapa sólo spawnéa gusanos: popup/bug/spam sólo pueden
	# venir de Lluvia de popups y Sobrecarga.
	_exige(int(tipos.get("popup", 0)) >= 5, \
			"Lluvia de popups no spawnió popups suficientes (%d)" % int(tipos.get("popup", 0)))
	_exige(int(tipos.get("spam", 0)) >= 5 and int(tipos.get("bug", 0)) >= 3, \
			"Sobrecarga no spawnió la oleada de Bug/Spam (spam %d, bug %d)" \
			% [int(tipos.get("spam", 0)), int(tipos.get("bug", 0))])
	_exige(congelado_observado, "Pantallazo azul no congeló enemigos (aturdir > 0 nunca observado)")
	_exige(reversible_ok, "Pantallazo azul: el congelamiento no fue reversible")
	_exige(modificador_observado > 1.0, "Pantallazo azul no redujo el spawn mientras estaba activo")
	var pantallazo_fin: Node = spawner.get_node_or_null("Eventos/pantallazo_azul")
	if pantallazo_fin != null:
		_exige(is_equal_approx(float(pantallazo_fin.get("modificador_spawn")), 1.0), \
				"Pantallazo azul: modificador_spawn no volvió a 1.0 (%.2f)" % float(pantallazo_fin.get("modificador_spawn")))
	for n in [spawner, pools, grid, jugador]:
		n.queue_free()
	await process_frame

## (S4) Objetos en el suelo: aparecen por tiempo, se recogen al tocar y
## aplican su efecto (cura 30 %, daño en área, daño+aturdimiento en radio).
func _comprobar_objetos_t8() -> void:
	print("-- T8: objetos en el suelo (S4) --")
	var ruta := "res://scripts/systems/objetos.gd"
	if not FileAccess.file_exists(ruta) or not ResourceLoader.exists("res://scenes/player.tscn"):
		return # ya reportado como falta
	_gs.call("set_state", 0)
	_gs.call("nueva_partida", 777) # JUGANDO: Objetos y jugador procesan
	var hay_infeccion := _gs.get("infeccion") != null
	var jugador: Node2D = load("res://scenes/player.tscn").instantiate()
	jugador.set("invulnerable", true)
	root.add_child(jugador)
	await process_frame
	var grid = load("res://scripts/systems/spatial_grid.gd").new()
	root.add_child(grid)
	var objs = load(ruta).new()
	if not objs.has_method("configurar") or not objs.has_method("spawn_item"):
		fallos.append("Objetos sin configurar(jugador, grid)/spawn_item(tipo, pos)")
		objs.queue_free()
		jugador.queue_free()
		grid.queue_free()
		await process_frame
		return
	objs.call("configurar", jugador, grid)
	root.add_child(objs)
	await process_frame
	# (a) Backup: cura 30 % de la vida máxima y baja la infección.
	jugador.set("vida", 40.0)
	if hay_infeccion:
		_gs.set("infeccion", 50.0)
	objs.call("spawn_item", "backup", jugador.global_position)
	await process_frame
	await process_frame
	_exige(absf(float(jugador.get("vida")) - 70.0) < 0.5, \
			"Backup no curó al 30 %% (vida %.1f, esperada 70)" % float(jugador.get("vida")))
	if hay_infeccion:
		_exige(absf(float(_gs.get("infeccion")) - 30.0) < 0.5, \
				"Backup no bajó la infección a 30 (%.1f)" % float(_gs.get("infeccion")))
	# (b) Formatear: daño en área alrededor del jugador (radio 55).
	var enemigo := _spawn_enemigo_prueba(grid, jugador, jugador.global_position + Vector2(40.0, 0.0))
	objs.call("spawn_item", "formatear", jugador.global_position)
	await process_frame
	await process_frame
	_exige(enemigo != null and is_instance_valid(enemigo) and float(enemigo.get("vida")) < 70.0, \
			"Formatear no dañó al enemigo cercano (vida %.1f)" % (float(enemigo.get("vida")) if enemigo != null and is_instance_valid(enemigo) else -1.0))
	# (c) Defrag: daño+aturdimiento en radio grande (90) y baja la infección.
	if hay_infeccion:
		_gs.set("infeccion", 50.0)
	var enemigo2 := _spawn_enemigo_prueba(grid, jugador, jugador.global_position + Vector2(0.0, 70.0))
	objs.call("spawn_item", "defrag", jugador.global_position)
	await process_frame
	await process_frame
	if enemigo2 != null and is_instance_valid(enemigo2):
		_exige(float(enemigo2.get("vida")) < 85.0, "Defrag no dañó al enemigo en radio 90 (vida %.1f)" % float(enemigo2.get("vida")))
		_exige(float(enemigo2.get("_aturdir")) > 0.0, "Defrag no aturdío al enemigo")
	else:
		fallos.append("Defrag: el enemigo de prueba no existe")
	if hay_infeccion:
		_exige(absf(float(_gs.get("infeccion")) - 40.0) < 0.5, \
				"Defrag no bajó la infección a 40 (%.1f)" % float(_gs.get("infeccion")))
	# (d) Spawn por tiempo: cerca del umbral 60-90 s aparece un objeto.
	if objs.has_method("activos"):
		objs.set("_acumulador", 90.0) # el umbral 60-90 s se alcanza en el próximo frame
		objs.set("_proximo", 90.0)
		var aparecido := false
		for i in 10:
			await process_frame
			if not (objs.call("activos") as Array).is_empty():
				aparecido = true
				break
		_exige(aparecido, "los objetos no aparecen con el temporizador (60-90 s)")
	else:
		fallos.append("Objetos sin activos() para la comprobación de spawn por tiempo")
	for n in [objs, jugador, grid]:
		n.queue_free()
	await process_frame

## Enemigo de prueba para los objetos: Gusano con velocidad 0 (no se mueve).
func _spawn_enemigo_prueba(grid: Node, jugador: Node2D, pos: Vector2) -> Node2D:
	if not ResourceLoader.exists("res://scenes/gusano.tscn"):
		return null
	var e: Node2D = load("res://scenes/gusano.tscn").instantiate()
	root.add_child(e)
	e.call("reset", pos, {"vida": 100.0, "velocidad": 0.0, "dano_contacto": 0.0,
			"grid": grid, "jugador": jugador})
	return e

## (S5) Nivel de infección: sube con el tiempo, penaliza spawn y XP, sube con
## la muerte de élites, se resetea por etapa y se ve en el HUD.
func _comprobar_infeccion_t8() -> void:
	print("-- T8: Nivel de infección (S5) --")
	if _gs == null:
		return
	if _gs.get("infeccion") == null or not (_gs.has_method("sumar_infeccion") and _gs.has_method("reducir_infeccion")):
		return # ya reportado como falta por las comprobaciones estáticas
	# (a) Reset por etapa y subida con el tiempo de etapa.
	_gs.call("nueva_partida", 1)
	_exige(is_equal_approx(float(_gs.get("infeccion")), 0.0), "la infección no arrancó en 0")
	var antes := float(_gs.get("infeccion"))
	_gs.call("_process", 10.0) # 10 s de etapa sin frames intermedios
	var despues := float(_gs.get("infeccion"))
	_exige(despues > antes, "la infección no sube con el tiempo de etapa (%.3f -> %.3f)" % [antes, despues])
	# (b) Sumar/reducir con tope 0..100.
	_gs.call("nueva_partida", 1)
	_gs.call("sumar_infeccion", 200.0)
	_exige(is_equal_approx(float(_gs.get("infeccion")), 100.0), "sumar_infeccion no topa en 100")
	_gs.call("reducir_infeccion", 500.0)
	_exige(is_equal_approx(float(_gs.get("infeccion")), 0.0), "reducir_infeccion no toca suelo en 0")
	# (c) La penalización proporcional elegida es de ritmo de spawn (hasta
	# +50 % a infección 100; ver game_state.gd): se comprueba con la misma
	# semilla en (d). No hay penalización de XP (la regla elegida está
	# documentada en FASES.md/README).
	# (d) Penalización de spawn: misma semilla, infección 100 spawnéa más.
	await _comprobar_penalizacion_spawn_infeccion()
	# (e) La muerte de un élite sube la infección.
	await _comprobar_infeccion_elite()
	# (f) HUD: barra con icono que refleja el medidor y aviso de evento.
	await _comprobar_hud_infeccion()

## (S5/d) Misma semilla y etapa: con infección 100 el spawner produce más
## bajas spawns en 30 s que con infección 0 (intervalo reducido hasta -33 %).
func _comprobar_penalizacion_spawn_infeccion() -> void:
	if _gs.get("infeccion") == null:
		return # ya reportado como falta
	var ruta_spawner := "res://scripts/systems/spawner.gd"
	var ruta_pools := "res://scripts/systems/pools_enemigos.gd"
	var ruta_stage := "res://scripts/systems/stage_data.gd"
	if not (ResourceLoader.exists(ruta_spawner) and ResourceLoader.exists(ruta_pools) \
			and ResourceLoader.exists(ruta_stage)):
		return
	var sd_script = load(ruta_stage)
	var stage = sd_script.new()
	stage.set("nombre_clave", "ETAPA_PLACA_BASE")
	stage.set("ruta_tileset", "res://assets/tilesets/placa_base.png")
	stage.set("duracion_segundos", 540.0)
	stage.set("tramos", [{
		"minuto_desde": 0,
		"roster": [{"tipo": "gusano", "peso": 10.0, "cantidad_lote": 1, "elite": false}],
		"densidad_min": 0.0,
		"intervalo_spawn": 1.0,
		"eventos": [],
	}])
	var pools = load(ruta_pools).new()
	root.add_child(pools)
	var grid = load("res://scripts/systems/spatial_grid.gd").new()
	root.add_child(grid)
	var jugador := Node2D.new()
	jugador.global_position = Vector2(90.0, 160.0)
	root.add_child(jugador)
	var spawner = load(ruta_spawner).new()
	root.add_child(spawner)
	await process_frame
	spawner.call("configurar", pools, grid, jugador)
	var delta := 1.0 / 30.0
	# Ventana A: infección 0.
	_gs.call("nueva_partida", 555)
	spawner.call("establecer_etapa", stage)
	spawner.call("sembrar", 31337)
	_gs.set("infeccion", 0.0)
	var base_a := int(spawner.call("tipos_spawnidos").get("gusano", 0))
	for i in range(int(30.0 / delta)):
		_gs.set("tiempo", float(i) * delta)
		spawner.call("_process", delta)
	var spawns_a := int(spawner.call("tipos_spawnidos").get("gusano", 0)) - base_a
	# Ventana B: infección 100, misma semilla.
	_gs.call("nueva_partida", 555)
	spawner.call("establecer_etapa", stage)
	spawner.call("sembrar", 31337)
	_gs.set("infeccion", 100.0)
	var base_b := int(spawner.call("tipos_spawnidos").get("gusano", 0))
	for i in range(int(30.0 / delta)):
		_gs.set("tiempo", float(i) * delta)
		spawner.call("_process", delta)
	_gs.set("infeccion", 0.0)
	var spawns_b := int(spawner.call("tipos_spawnidos").get("gusano", 0)) - base_b
	_exige(spawns_a > 0, "sin infección el spawner no spawnéó nada en 30 s (%d)" % spawns_a)
	_exige(spawns_b > spawns_a, "la infección no aumentó el spawn (inf 0: %d, inf 100: %d)" % [spawns_a, spawns_b])
	for n in [spawner, pools, grid, jugador]:
		n.queue_free()
	await process_frame

## (S5/e) Morir un élite sube la infección (la corrupción se libera al morir).
func _comprobar_infeccion_elite() -> void:
	if _gs.get("infeccion") == null:
		return # ya reportado como falta
	var ruta_spawner := "res://scripts/systems/spawner.gd"
	var ruta_pools := "res://scripts/systems/pools_enemigos.gd"
	var ruta_stage := "res://scripts/systems/stage_data.gd"
	if not (ResourceLoader.exists(ruta_spawner) and ResourceLoader.exists(ruta_pools) \
			and ResourceLoader.exists(ruta_stage)):
		return
	var sd_script = load(ruta_stage)
	var stage = sd_script.new()
	stage.set("nombre_clave", "ETAPA_PLACA_BASE")
	stage.set("ruta_tileset", "res://assets/tilesets/placa_base.png")
	stage.set("duracion_segundos", 540.0)
	stage.set("tramos", [{
		"minuto_desde": 0,
		"roster": [{"tipo": "gusano", "peso": 10.0, "cantidad_lote": 1, "elite": false}],
		"densidad_min": 0.0,
		"intervalo_spawn": 1.0,
		"eventos": [],
	}])
	var pools = load(ruta_pools).new()
	root.add_child(pools)
	var grid = load("res://scripts/systems/spatial_grid.gd").new()
	root.add_child(grid)
	var jugador := Node2D.new()
	jugador.global_position = Vector2(90.0, 160.0)
	root.add_child(jugador)
	var spawner = load(ruta_spawner).new()
	root.add_child(spawner)
	await process_frame
	spawner.call("configurar", pools, grid, jugador)
	spawner.call("establecer_etapa", stage)
	_gs.call("nueva_partida", 42)
	var capturado: Array = []
	spawner.connect("miniboss_spawn", func(n: Node) -> void: capturado.append(n))
	spawner.call("spawn_miniboss", "ransomware", 1)
	_exige(not capturado.is_empty(), "no se spawnéó el élite de prueba")
	if not capturado.is_empty():
		_gs.set("infeccion", 0.0)
		capturado[0].call("recibir_dano", 999999.0) # muerte sincrónica
		_exige(is_equal_approx(float(_gs.get("infeccion")), 5.0), \
				"morir un élite no subió la infección a 5 (%.2f)" % float(_gs.get("infeccion")))
	_gs.set("infeccion", 0.0)
	for n in [spawner, pools, grid, jugador]:
		n.queue_free()
	await process_frame

## (S5/f) El HUD muestra la infección (barra propia con icono) y el aviso de
## evento como subtítulo accesible; el medidor se resetea por etapa.
func _comprobar_hud_infeccion() -> void:
	if not ResourceLoader.exists("res://scenes/hud.tscn"):
		return # ya reportado como falta
	if _gs.get("infeccion") == null:
		return # ya reportado como falta
	_gs.call("nueva_partida", 9)
	_gs.set("infeccion", 42.0)
	var hud = load("res://scenes/hud.tscn").instantiate()
	root.add_child(hud)
	await process_frame
	await process_frame
	var barra: Control = hud.get_node_or_null("%BarraInfeccion")
	_exige(barra != null, "el HUD no tiene %BarraInfeccion")
	if barra == null:
		hud.queue_free()
		await process_frame
		return
	# UI Kit v2 (T2, S5): barra segmentada; 42 % con 5 segmentos = 2 llenos.
	_exige(int(barra.get("segmentos_llenos")) == 2, \
			"la barra de infección no refleja GameState.infeccion (%d segmentos)" \
			% int(barra.get("segmentos_llenos")))
	var icono: TextureRect = hud.get_node_or_null("%IconoInfeccion")
	_exige(icono != null and icono.texture != null, "la barra de infección no tiene icono")
	# Aviso de evento (subtítulo accesible reusa la etiqueta Aviso del HUD).
	if hud.has_method("mostrar_aviso_evento"):
		hud.call("mostrar_aviso_evento", "pantallazo_azul")
		await process_frame
		var aviso: Label = hud.get_node_or_null("%Aviso")
		_exige(aviso != null and aviso.visible and str(aviso.text) == tr("EVENTO_PANTALLAZO_AZUL"), \
				"el aviso de evento no se mostró (%s)" % (str(aviso.text) if aviso != null else "sin nodo"))
	# Reset por etapa.
	_gs.call("nueva_partida", 9)
	_exige(is_equal_approx(float(_gs.get("infeccion")), 0.0), "la infección no se resetea al empezar etapa")
	await process_frame
	_exige(int(barra.get("segmentos_llenos")) == 0, "la barra de infección no se reseteó (%d segmentos)" \
			% int(barra.get("segmentos_llenos")))
	hud.queue_free()
	await process_frame

## (S10) Rendimiento headless: con los 6 tipos + jefe la población llega a
## 300+ activas, los sub-pools por tipo no crecen y se mide el FPS observado.
## La densidad se fuerza con una StageData de prueba (densidad_min 300).
func _comprobar_densidad_t8() -> void:
	print("-- T8: rendimiento con densidad 300+ (S10) --")
	var ruta_spawner := "res://scripts/systems/spawner.gd"
	var ruta_pools := "res://scripts/systems/pools_enemigos.gd"
	var ruta_stage := "res://scripts/systems/stage_data.gd"
	if not (ResourceLoader.exists(ruta_spawner) and ResourceLoader.exists(ruta_pools) \
			and ResourceLoader.exists(ruta_stage)):
		return
	var sd_script = load(ruta_stage)
	var stage = sd_script.new()
	stage.set("nombre_clave", "ETAPA_PLACA_BASE")
	stage.set("ruta_tileset", "res://assets/tilesets/placa_base.png")
	stage.set("duracion_segundos", 540.0)
	stage.set("tramos", [{
		"minuto_desde": 0,
		"roster": [
			{"tipo": "gusano", "peso": 8.0, "cantidad_lote": 2, "elite": false},
			{"tipo": "troyano", "peso": 2.0, "cantidad_lote": 1, "elite": false},
			{"tipo": "popup", "peso": 3.0, "cantidad_lote": 1, "elite": false},
			{"tipo": "spam", "peso": 5.0, "cantidad_lote": 3, "elite": false},
			{"tipo": "bug", "peso": 3.0, "cantidad_lote": 1, "elite": false},
			{"tipo": "ransomware", "peso": 1.0, "cantidad_lote": 1, "elite": true},
		],
		"densidad_min": 300.0,
		"intervalo_spawn": 0.5,
		"eventos": [],
	}])
	stage.set("jefe", {"escena": "res://scenes/enemies/kernel_corrupto.tscn", "minuto": 2.0})
	_gs.call("set_state", 0)
	var pools = load(ruta_pools).new()
	root.add_child(pools)
	await process_frame
	# Totales de cada sub-pool al inicio: no deben crecer durante la prueba.
	var totales_antes := {}
	for tipo in pools.call("tipos"):
		var sub: Node = pools.get_node_or_null("Pool_" + str(tipo))
		totales_antes[str(tipo)] = int(sub.get("total")) if sub != null else -1
	var grid = load("res://scripts/systems/spatial_grid.gd").new()
	root.add_child(grid)
	var jugador := Node2D.new()
	jugador.global_position = Vector2(90.0, 160.0)
	jugador.add_to_group("jugador")
	root.add_child(jugador)
	var spawner = load(ruta_spawner).new()
	root.add_child(spawner)
	await process_frame
	spawner.call("configurar", pools, grid, jugador)
	spawner.call("establecer_etapa", stage)
	_gs.call("nueva_partida", 2024)
	spawner.call("sembrar", 99)
	var jefes: Array = []
	if spawner.has_signal("jefe_spawn"):
		spawner.connect("jefe_spawn", func(n: Node) -> void: jefes.append(n))
	Engine.time_scale = 30.0
	var t0 := Time.get_ticks_msec()
	var max_activos := 0
	var fps_frames := 0
	var fps_t0 := -1
	var pools_crecieron := false
	while (Time.get_ticks_msec() - t0) / 1000.0 < 25.0:
		var activos: int = int(pools.get("activos"))
		max_activos = maxi(max_activos, activos)
		if activos >= 300:
			if fps_t0 < 0:
				fps_t0 = Time.get_ticks_msec()
			fps_frames += 1
		if not pools_crecieron:
			for tipo in totales_antes:
				var sub: Node = pools.get_node_or_null("Pool_" + str(tipo))
				if sub != null and int(sub.get("total")) != int(totales_antes[tipo]):
					pools_crecieron = true
		if max_activos >= 300 and not jefes.is_empty() and fps_frames > 90:
			break # objetivo cumplido: salir antes
		await process_frame
	Engine.time_scale = 1.0
	var fps := 0.0
	if fps_frames > 1 and fps_t0 > 0:
		fps = fps_frames * 1000.0 / float(Time.get_ticks_msec() - fps_t0)
	print("   FPS headless con >= 300 enemigos: %.1f (población máx %d, jefe spawnido: %s)" \
			% [fps, max_activos, not jefes.is_empty()])
	_exige(max_activos >= 300, "la población no llegó a 300 activas (máx %d)" % max_activos)
	_exige(not jefes.is_empty(), "el jefe no apareció durante la densidad 300")
	var tipos: Dictionary = spawner.call("tipos_spawnidos")
	for e in TODOS_ENEMIGOS_FASE3:
		_exige(int(tipos.get(e, 0)) > 0, "el tipo %s no apareció en la densidad 300" % e)
	_exige(not pools_crecieron, "algún sub-pool creció con densidad 300")
	_exige(int(pools.get("total")) == 320, "el total de pools cambió (%d != 320)" % int(pools.get("total")))
	for j in jefes:
		if is_instance_valid(j):
			j.queue_free()
	for n in [spawner, pools, grid, jugador]:
		n.queue_free()
	await process_frame

## (S10) Simulación de etapa completa con jefe: núcleo (Kernel Corrupto al
## minuto 7) hasta el fin (victoria por jefe muerto o escaneo 100 %).
func _simular_nucleo() -> void:
	print("-- T8: simulación de etapa completa con jefe (núcleo) --")
	if not ResourceLoader.exists("res://scenes/main.tscn"):
		return
	_gs.call("set_state", 0)
	var main = load("res://scenes/main.tscn").instantiate()
	main.set("semilla_partida", SEMILLA_FIJA)
	main.set("omitir_menu", true)
	_gs.set("etapa_solicitada", 4) # núcleo: main lo lee al arrancar
	root.add_child(main)
	await process_frame
	await process_frame
	var jugador: Node = main.get_node_or_null("Jugador")
	var pool: Node = main.get_node_or_null("Enemigos/Pool")
	if jugador == null or pool == null:
		fallos.append("núcleo: main.tscn sin Jugador o sin Enemigos/Pool")
		main.queue_free()
		_gs.set("etapa_solicitada", -1)
		await process_frame
		return
	jugador.set("invulnerable", true)
	var spawner: Node = main.get_node_or_null("Spawner")
	var jefes: Array = []
	if spawner != null and spawner.has_signal("jefe_spawn"):
		spawner.connect("jefe_spawn", func(n: Node) -> void: jefes.append(n))
	var panel = main.get_node_or_null("PanelNivel")
	Engine.time_scale = TIME_SCALE_PRUEBA
	var t0 := Time.get_ticks_msec()
	var max_activos := 0
	while float(_gs.call("progreso_escaneo")) < 1.0 and not bool(_gs.call("ha_terminado")):
		if (Time.get_ticks_msec() - t0) / 1000.0 > LIMITE_PARED_S:
			fallos.append("la simulación de núcleo no terminó en %.0f s reales (escaneo %.1f %%)" \
					% [LIMITE_PARED_S, float(_gs.call("progreso_escaneo")) * 100.0])
			break
		max_activos = maxi(max_activos, int(pool.get("activos")))
		if panel != null and bool(panel.call("esta_abierto")):
			panel.call("aceptar_primera_para_prueba")
		await process_frame
	Engine.time_scale = 1.0
	_exige(not jefes.is_empty(), "núcleo: el jefe Kernel Corrupto no apareció en la partida")
	_exige(bool(_gs.call("ha_terminado")), "núcleo: la partida no terminó en FIN")
	_exige(int(_gs.get("bajas")) > 0, "núcleo: el contador de bajas no subió")
	_exige(max_activos <= int(pool.get("total")), \
			"núcleo: más enemigos activos (%d) que el pool (%d)" % [max_activos, int(pool.get("total"))])
	print("   tiempo de juego: %.0f s | bajas: %d | nivel: %d | población máx: %d / pool %d | jefe spawnido: %s" \
			% [float(_gs.get("tiempo")), int(_gs.get("bajas")), int(_gs.get("nivel")), \
				max_activos, int(pool.get("total")), not jefes.is_empty()])
	main.queue_free()
	_gs.set("etapa_solicitada", -1) # no interferir con otras simulaciones
	await process_frame

# --- Bugfix táctil web (T9, S1-S3): grupo del joystick + entrada en navegador --

## (S1/S2) El nodo Joystick de main.tscn pertenece al grupo "joystick_tactil"
## (player.gd lo busca por ese grupo) y, con Platform.has_touch() activo y
## GameState.jugando(), un InputEventScreenTouch/ScreenDrag produce dirección
## analógica en el joystick y movimiento del jugador en la dirección esperada.
## (S3) El gate jugando() mantiene el joystick inerte en PAUSA (panel de
## nivel) y Platform.has_touch() no revienta en headless.
func _comprobar_tactil_web() -> void:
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
	# Partida real con el nodo Joystick de main.tscn.
	var main = load("res://scenes/main.tscn").instantiate()
	main.set("semilla_partida", SEMILLA_FIJA)
	main.set("omitir_menu", true)
	root.add_child(main)
	await process_frame
	await process_frame
	var joystick: Node = main.get_node_or_null("Joystick")
	var jugador: Node = main.get_node_or_null("Jugador")
	_exige(joystick != null, "main.tscn sin nodo Joystick")
	_exige(jugador != null, "main.tscn sin nodo Jugador")
	if joystick == null or jugador == null:
		main.queue_free()
		_gs.call("set_state", 0)
		await process_frame
		return
	# (a) El nodo pertenece al grupo que player.gd:92 busca.
	_exige(joystick.is_in_group("joystick_tactil"), \
			"el nodo Joystick no pertenece al grupo joystick_tactil (player.gd no recibe la dirección)")
	jugador.set("invulnerable", true)
	# (b) Toque + arrastre hacia arriba con la partida en curso.
	_gs.call("nueva_partida", SEMILLA_FIJA)
	await process_frame
	var pos_antes: Vector2 = jugador.global_position
	var toque := InputEventScreenTouch.new()
	toque.index = 0
	toque.pressed = true
	toque.position = Vector2(90.0, 160.0)
	Input.parse_input_event(toque)
	var arrastre := InputEventScreenDrag.new()
	arrastre.index = 0
	# 150 px hacia arriba: el delta se satura al radio del stick cualquiera
	# sea la escala de eventos (ventana 540x960 -> viewport 180x320).
	arrastre.position = Vector2(90.0, 10.0)
	Input.parse_input_event(arrastre)
	await process_frame
	var dir_js: Vector2 = joystick.get("direccion")
	_exige(dir_js.length() > 0.5, "el joystick no registró la dirección del arrastre (%s)" % dir_js)
	_exige(dir_js.y < -0.5, "la dirección del joystick no es hacia arriba (%s)" % dir_js)
	# El jugador termina moviéndose en la dirección esperada (hacia arriba).
	for i in 30:
		await process_frame
	_exige(jugador.global_position.y < pos_antes.y - 10.0, \
			"el jugador no se movió hacia arriba con el joystick (y %.1f -> %.1f)" % [pos_antes.y, jugador.global_position.y])
	# Soltar el toque resetea la dirección.
	var suelta := InputEventScreenTouch.new()
	suelta.index = 0
	suelta.pressed = false
	suelta.position = Vector2(90.0, 130.0)
	Input.parse_input_event(suelta)
	await process_frame
	_exige(joystick.get("direccion") == Vector2.ZERO, \
			"soltar el toque no reseteó la dirección del joystick (%s)" % joystick.get("direccion"))
	# (c) Gate jugando(): en PAUSA (panel de nivel abierto) el joystick es
	# inerte aunque reciba el toque directamente.
	_gs.call("set_state", 2) # PAUSA
	var toque_pausa := InputEventScreenTouch.new()
	toque_pausa.index = 0
	toque_pausa.pressed = true
	toque_pausa.position = Vector2(90.0, 160.0)
	joystick.call("_input", toque_pausa)
	_exige(joystick.get("direccion") == Vector2.ZERO, \
			"el joystick procesó un toque con la partida en PAUSA (gate jugando() roto)")
	# Limpieza.
	_gs.call("set_state", 0)
	main.queue_free()
	await process_frame

# --- Bugfix joystick desplazado en web móvil (T12): las posiciones de evento
# --- (espacio de ventana) deben convertirse al espacio del canvas donde dibuja
# --- _draw(). Con stretch canvas_items + escala entera + centrado, ventana ≠
# --- viewport y sin la conversión la base del joystick flotante aparece
# --- desplazada del dedo tocado (el error crece con la distancia al origen).

## (a) Unitario de la matemática con transformaciones sintéticas: la escala
## headless es 1 (identidad), así que el desplazamiento no es reproducible
## headless directamente; la transformación sintética (escala 3, con y sin
## offset) ejerce la conversión ventana -> canvas que aplica el fix.
## (b) Integración (ruta táctil, vía _input real con parse_input_event): el
## origen y el palo del stick deben ser la posición ENTREGADA por el pipeline
## pasada por la transformación viva del viewport (ct_inv). Arnés: en headless
## la cola de Input pre-convierte las posiciones inyectadas por la escala
## entera ventana/viewport (540x960 -> /3) antes de entregarlas a _input, y la
## ct del canvas puede cambiar entre frames (artefacto headless observado:
## offset y ~0.32 px, no determinista); por eso un oyente captura, por
## evento, la posición entregada JUNTO con la ct de ese instante, y la
## expectativa se calcula con ellas (el _input del oyente y el del joystick
## corren de forma sincrónica en el mismo frame, con la misma ct). Con la escala viva del
## canvas = 1 esta parte es guarda de regresión del cableado; la
## discriminación de la conversión la llevan el unitario (a) y la inspección
## de código (d).
## (c) Integración (ruta ratón-web): igual con _input_ratón directo (la
## llamada directa no pasa por el pipeline: la posición entregada es la
## enviada), con la ct releída al inicio de la región síncrona;
## Platform.is_web() no es falseable en headless.
## (d) Inspección de código: las tres rutas (táctil abajo, arrastre y ratón
## web) deben pasar por el helper _pos_en_canvas.
func _comprobar_joystick_canvas() -> void:
	print("-- Joystick en espacio canvas: conversión ventana -> dibujo (T12) --")
	var ruta_script := "res://scripts/systems/touch_joystick.gd"
	_exige(FileAccess.file_exists(ruta_script), "falta " + ruta_script)
	if not FileAccess.file_exists(ruta_script):
		return
	var s = load(ruta_script)
	_exige(s != null, "no se pudo cargar touch_joystick.gd")
	if s == null:
		return
	# (a) Matemática sintética del helper estático (ver unidad abajo). El guard
	# evita un error de llamada seca (mata la coroutine y da un falso CHECK
	# OK); has_method cubre métodos estáticos (comprobado en 4.8).
	if s.has_method("ventana_a_canvas"):
		_comprobar_ventana_a_canvas_unitario(s)
	else:
		_exige(false, \
				"T12a: touch_joystick.gd sin ventana_a_canvas(pos, transform) (helper estático testeable)")
	# (d) Inspección de código: cada ruta debe convertir su posición con el
	# helper (en headless la escala del canvas es 1 y no hay otra forma de
	# exigir el cableado de las tres rutas).
	var fuente := FileAccess.get_file_as_string(ruta_script)
	for trecho in ["_pos_en_canvas(toque.position)", "_pos_en_canvas(arrastre.position)", \
			"_pos_en_canvas(boton.position)", "_pos_en_canvas(m.position)"]:
		_exige(fuente.contains(str(trecho)), \
				"T12d: touch_joystick.gd sin %s (las tres rutas deben pasar por el helper _pos_en_canvas)" % str(trecho))
	# (b) Integración táctil por la ruta real (_input vía parse_input_event).
	var plat: Node = root.get_node_or_null("Platform")
	if plat != null and "_touch_cache" in plat:
		plat.set("_touch_cache", true)
		plat.set("_cache_listo", true)
	var main = load("res://scenes/main.tscn").instantiate()
	main.set("semilla_partida", SEMILLA_FIJA)
	main.set("omitir_menu", true)
	root.add_child(main)
	await process_frame
	await process_frame
	var joystick: Node = main.get_node_or_null("Joystick")
	if joystick == null:
		fallos.append("T12: main.tscn sin nodo Joystick")
		main.queue_free()
		_gs.call("set_state", 0)
		await process_frame
		return
	_gs.call("nueva_partida", SEMILLA_FIJA)
	await process_frame
	var vp: Viewport = joystick.get_viewport()
	var ct: Transform2D = vp.get_canvas_transform()
	var radio: float = float(joystick.get("_radio"))
	print("   transform canvas vivo: %s (escala %.2f)" % [ct, ct.get_scale().x])
	# Oyente de posiciones entregadas: el pipeline headless pre-convierte las
	# posiciones inyectadas (escala entera ventana/viewport) antes de _input,
	# y la ct del canvas puede cambiar entre frames (artefacto headless no
	# determinista): se captura posición + ct por evento.
	var oyente := Node.new()
	var oyente_script := GDScript.new()
	oyente_script.source_code = "extends Node\nvar capturas: Array = []\nfunc _input(event: InputEvent) -> void:\n\tif event is InputEventScreenTouch:\n\t\tcapturas.append([(event as InputEventScreenTouch).position, get_viewport().get_canvas_transform()])\n\telif event is InputEventScreenDrag:\n\t\tcapturas.append([(event as InputEventScreenDrag).position, get_viewport().get_canvas_transform()])\n"
	oyente_script.reload()
	oyente.set_script(oyente_script)
	root.add_child(oyente)
	# Toque abajo + arrastre: origen y palo deben ser la posición entregada
	# pasada por el helper (ct_inv), con el delta saturado al radio.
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
	_exige(capt.size() == 2, "T12b: el oyente no capturó los 2 eventos táctiles (%d)" % capt.size())
	if capt.size() == 2:
		var cap_toque: Array = capt[0]
		var cap_arrastre: Array = capt[1]
		var d_toque: Vector2 = cap_toque[0]
		var d_arrastre: Vector2 = cap_arrastre[0]
		var origen_esperado: Vector2 = (cap_toque[1] as Transform2D).affine_inverse() * d_toque
		var origen_real: Vector2 = joystick.get("_origen")
		_exige(origen_real.is_equal_approx(origen_esperado), \
				"T12b: el origen del joystick no es ct_inv * posición entregada (real %s, esperado %s)" \
				% [origen_real, origen_esperado])
		var palo_esperado: Vector2 = (cap_arrastre[1] as Transform2D).affine_inverse() * d_arrastre - origen_esperado
		if palo_esperado.length() > radio:
			palo_esperado = palo_esperado.normalized() * radio
		var palo_real: Vector2 = joystick.get("_palo")
		_exige(palo_real.is_equal_approx(palo_esperado), \
				"T12b: el palo del joystick no es el delta entregado en espacio canvas (real %s, esperado %s)" \
				% [palo_real, palo_esperado])
		var dir_esperada: Vector2 = palo_esperado / radio
		var dir_real: Vector2 = joystick.get("direccion")
		_exige(dir_real.is_equal_approx(dir_esperada), \
				"T12b: la dirección no es palo/radio en espacio canvas (real %s, esperada %s)" \
				% [dir_real, dir_esperada])
	# (c) Ruta ratón-web: _input_ratón directo (is_web no es falseable aquí y
	# la llamada directa no pasa por el pipeline de entrada). Región síncrona:
	# la ct releída aquí es la que verá el script en cada llamada.
	joystick.call("reiniciar")
	var ct_c: Transform2D = joystick.get_viewport().get_canvas_transform()
	var ct_c_inv := ct_c.affine_inverse()
	var pos_arrastre := Vector2(270, 450)
	var m_boton := InputEventMouseButton.new()
	m_boton.button_index = MOUSE_BUTTON_LEFT
	m_boton.pressed = true
	m_boton.position = pos_toque
	joystick.call("_input_ratón", m_boton)
	var origen_ratón: Vector2 = joystick.get("_origen")
	_exige(origen_ratón.is_equal_approx(ct_c_inv * pos_toque), \
			"T12c: el origen del ratón-web no es ct_inv * posición (real %s, esperado %s)" \
			% [origen_ratón, ct_c_inv * pos_toque])
	var m_mueve := InputEventMouseMotion.new()
	m_mueve.position = pos_arrastre
	joystick.call("_input_ratón", m_mueve)
	var palo_ratón_esperado: Vector2 = ct_c_inv * pos_arrastre - origen_ratón
	if palo_ratón_esperado.length() > radio:
		palo_ratón_esperado = palo_ratón_esperado.normalized() * radio
	var palo_ratón: Vector2 = joystick.get("_palo")
	_exige(palo_ratón.is_equal_approx(palo_ratón_esperado), \
			"T12c: el palo del ratón-web no es el delta en espacio canvas (real %s, esperado %s)" \
			% [palo_ratón, palo_ratón_esperado])
	var m_suelta := InputEventMouseButton.new()
	m_suelta.button_index = MOUSE_BUTTON_LEFT
	m_suelta.pressed = false
	m_suelta.position = pos_arrastre
	joystick.call("_input_ratón", m_suelta)
	_exige(joystick.get("direccion") == Vector2.ZERO, \
			"T12c: soltar el botón no reseteó la dirección (%s)" % str(joystick.get("direccion")))
	# Limpieza.
	oyente.queue_free()
	_gs.call("set_state", 0)
	main.queue_free()
	await process_frame

## (a) Unitario de la conversión con transformaciones sintéticas: la escala
## headless es 1 (identidad) y el desplazamiento no es reproducible headless
## directamente; escala 3 sin offset y con offset ejercitan la matemática
## ventana -> canvas que aplica el fix (ventana 540x960 -> viewport 180x320:
## ventana (270,480) debe dar viewport (90,160)).
func _comprobar_ventana_a_canvas_unitario(s: Object) -> void:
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
# --- panel de nivel, origen del rayo Scan_Beam, fondo infinito y jefes reales.

func _comprobar_cementerio() -> void:
	print("-- Bugfix cementerio (T10): S1 dirección, S2 rayo, S3 fondo, S4 jefes --")
	await _comprobar_cementerio_s1()
	await _comprobar_cementerio_s2()
	await _comprobar_cementerio_s3()
	await _comprobar_cementerio_s4_placa()
	await _comprobar_cementerio_s4_nucleo()

## (S1) Al cerrar el panel de nivel la dirección del joystick debe quedar
## reseteada: el soltado del toque/ratón ocurrido durante la pausa no llega al
## joystick (nodo pausable), así que la última dirección quedaba pegada y el
## jugador seguía avanzando al reanudar. Se abre el panel con el toque aún
## mantenido (sin enviar soltado, como en el bug real) y se exige: dirección
## cero y jugador quieto sin toque nuevo.
func _comprobar_cementerio_s1() -> void:
	var plat: Node = root.get_node_or_null("Platform")
	if plat != null and "_touch_cache" in plat:
		plat.set("_touch_cache", true)
		plat.set("_cache_listo", true)
	var main = load("res://scenes/main.tscn").instantiate()
	main.set("semilla_partida", SEMILLA_FIJA)
	main.set("omitir_menu", true)
	root.add_child(main)
	await process_frame
	await process_frame
	var joystick: Node = main.get_node_or_null("Joystick")
	var jugador: Node = main.get_node_or_null("Jugador")
	var panel: Node = main.get_node_or_null("PanelNivel")
	if joystick == null or jugador == null or panel == null:
		fallos.append("cementerio S1: main.tscn sin Joystick/Jugador/PanelNivel")
		main.queue_free()
		_gs.call("set_state", 0)
		await process_frame
		return
	jugador.set("invulnerable", true)
	_gs.call("nueva_partida", SEMILLA_FIJA)
	await process_frame
	# Toque + arrastre hacia arriba: el joystick registra dirección y el
	# jugador empieza a moverse (el toque queda MANTENIDO a propósito).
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
	# El panel de nivel se abre con el toque aún mantenido; el soltado durante
	# la pausa no se envía (es justo el evento que se perdía en el bug).
	_gs.call("ganar_xp", int(_gs.call("xp_necesaria")))
	await process_frame
	_exige(bool(panel.call("esta_abierto")), "S1: el panel no se abrió al subir de nivel")
	panel.call("aceptar_primera_para_prueba")
	await process_frame
	_exige(bool(_gs.call("jugando")), "S1: el juego no se reanudó tras aceptar la mejora")
	# (a) La dirección del joystick debe quedar a cero (antes del fix pegaba).
	_exige(joystick.get("direccion") == Vector2.ZERO, \
			"S1: la dirección del joystick persiste tras cerrar el panel (%s)" % str(joystick.get("direccion")))
	# (b) Sin toque nuevo, el jugador no debe moverse.
	var pos_cierre: Vector2 = jugador.global_position
	await _cementerio_frames(panel, 30)
	var deriva: float = pos_cierre.distance_to(jugador.global_position)
	_exige(deriva < 0.5, \
			"S1: el jugador sigue avanzando tras cerrar el panel (deriva %.1f px)" % deriva)
	_gs.call("set_state", 0)
	main.queue_free()
	await process_frame

## (S2) El origen del rayo Scan_Beam debe seguir al jugador mientras el rayo
## está activo (antes se fijaba a la posición del disparo). Fuego determinista
## sin ticks del árbol entre pasos: enemigo a 40 px, disparo manual, mover al
## jugador 120 px y comprobar que el origen se actualizó.
func _comprobar_cementerio_s2() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	main.set("semilla_partida", SEMILLA_FIJA)
	main.set("omitir_menu", true)
	root.add_child(main)
	await process_frame
	await process_frame
	var jugador: Node = main.get_node_or_null("Jugador")
	var spawner: Node = main.get_node_or_null("Spawner")
	var arsenal: Node = null
	if jugador != null:
		arsenal = jugador.get_node_or_null("Arsenal")
	if jugador == null or arsenal == null or spawner == null:
		fallos.append("cementerio S2: main.tscn sin Jugador/Arsenal/Spawner")
		main.queue_free()
		_gs.call("set_state", 0)
		await process_frame
		return
	jugador.set("invulnerable", true)
	_exige(arsenal.call("agregar_arma", load("res://resources/weapons/scan_beam.tres")), \
			"S2: no se pudo agregar Scan_Beam al arsenal")
	# Enemigo dentro del rango del rayo (rango 140): gusano a 40 px.
	var enemigo: Node2D = spawner.call("_spawnear", "gusano", false, \
			jugador.global_position + Vector2(40.0, 0.0))
	_exige(enemigo != null, "S2: no se pudo spawnear el enemigo de prueba")
	# Fuego determinista: cooldown a 0 y un tick manual (sin ticks del árbol).
	for a in arsenal.get("armas"):
		a["cooldown"] = 0.0
	arsenal.call("_physics_process", 1.0 / 60.0)
	var rayo: Line2D = arsenal.get("_rayo")
	_exige(rayo != null and rayo.visible, "S2: el rayo no quedó visible tras disparar")
	if rayo == null or not rayo.visible or rayo.points.size() != 2:
		main.queue_free()
		_gs.call("set_state", 0)
		await process_frame
		return
	var pos_antigua: Vector2 = jugador.global_position
	_exige((rayo.points[0] as Vector2).distance_to(pos_antigua) < 0.5, \
			"S2: el origen del rayo no arrancó en el jugador")
	# Mover al jugador 120 px y avanzar otro tick con el rayo aún activo.
	jugador.global_position = pos_antigua + Vector2(120.0, 0.0)
	arsenal.call("_physics_process", 0.01)
	_exige(float(arsenal.get("_rayo_t")) > 0.0, \
			"S2: el rayo expiró antes de la comprobación")
	var nueva_pos: Vector2 = jugador.global_position
	_exige((rayo.points[0] as Vector2).distance_to(nueva_pos) < 0.5, \
			"S2: el origen del rayo no sigue al jugador (origen %s, jugador %s)" \
			% [str(rayo.points[0]), str(nueva_pos)])
	main.queue_free()
	_gs.call("set_state", 0)
	await process_frame

## (S3) El TileMap de fondo debe seguir al jugador: tras moverlo 2000 px (y un
## segundo movimiento), el área pintada debe seguir cubriéndolo y el nodo debe
## quedar cuantizado a la rejilla de tiles. Antes del fix el TileMap era
## finito y fuera del área pintada se jugaba sin fondo.
func _comprobar_cementerio_s3() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	main.set("semilla_partida", SEMILLA_FIJA)
	main.set("omitir_menu", true)
	root.add_child(main)
	await process_frame
	await process_frame
	var mapa: TileMap = main.get_node_or_null("Fondo")
	var jugador: Node = main.get_node_or_null("Jugador")
	var panel: Node = main.get_node_or_null("PanelNivel")
	if mapa == null or jugador == null:
		fallos.append("cementerio S3: main.tscn sin Fondo/Jugador")
		main.queue_free()
		_gs.call("set_state", 0)
		await process_frame
		return
	jugador.set("invulnerable", true)
	_exige(mapa.tile_set != null, "S3: el Fondo no tiene tile_set")
	if mapa.tile_set == null:
		main.queue_free()
		_gs.call("set_state", 0)
		await process_frame
		return
	var tsz: Vector2i = mapa.tile_set.tile_size
	# (a) Mover al jugador 2000 px a la derecha: el fondo debe seguirlo.
	jugador.global_position += Vector2(2000.0, 0.0)
	await _cementerio_frames(panel, 12)
	_exige(_cementerio_cubre_jugador(mapa, jugador, tsz), \
			"S3: el fondo no cubre al jugador tras moverlo 2000 px (jugador en %s, mapa en %s)" \
			% [str(jugador.global_position), str(mapa.position)])
	_exige(is_equal_approx(fmod(mapa.position.x, float(tsz.x)), 0.0) \
				and is_equal_approx(fmod(mapa.position.y, float(tsz.y)), 0.0), \
			"S3: el TileMap de fondo no queda cuantizado a la rejilla de tiles (%s)" % str(mapa.position))
	# (b) Segundo movimiento (hacia arriba): debe seguir cubriendo.
	jugador.global_position += Vector2(0.0, -1500.0)
	await _cementerio_frames(panel, 12)
	_exige(_cementerio_cubre_jugador(mapa, jugador, tsz), \
			"S3: el fondo no cubre al jugador tras el segundo movimiento")
	_gs.call("set_state", 0)
	main.queue_free()
	await process_frame

## Espera n frames aceptando mejoras si el panel de nivel se abre (la prueba
## no debe depender del ritmo de subidas de la partida).
func _cementerio_frames(panel: Node, n: int) -> void:
	for i in n:
		if panel != null and bool(panel.call("esta_abierto")):
			panel.call("aceptar_primera_para_prueba")
		await process_frame

## true si la celda del jugador cae dentro del rango de celdas pintadas.
func _cementerio_cubre_jugador(mapa: TileMap, jugador: Node, tsz: Vector2i) -> bool:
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
	var local: Vector2 = jugador.global_position - mapa.global_position
	var cx := int(floorf(local.x / float(tsz.x)))
	var cy := int(floorf(local.y / float(tsz.y)))
	return cx >= min_x and cx <= max_x and cy >= min_y and cy <= max_y

## (S4) Reproducción en la escena real: etapa placa_base con semilla fija — el
## miniboss ransomware del minuto 4 debe spawnar y ACTIVARSE de verdad (nodo
## dentro del árbol, activo y visible, vida > 0, élite) y la barra de jefe del
## HUD debe mostrarse (no solo la lógica del spawner aislado).
func _comprobar_cementerio_s4_placa() -> void:
	_gs.call("set_state", 0)
	var main = load("res://scenes/main.tscn").instantiate()
	main.set("semilla_partida", SEMILLA_FIJA)
	main.set("omitir_menu", true)
	root.add_child(main)
	await process_frame
	await process_frame
	var jugador: Node = main.get_node_or_null("Jugador")
	var spawner: Node = main.get_node_or_null("Spawner")
	var panel: Node = main.get_node_or_null("PanelNivel")
	if jugador == null or spawner == null:
		fallos.append("cementerio S4 placa: main.tscn sin Jugador/Spawner")
		main.queue_free()
		_gs.call("set_state", 0)
		await process_frame
		return
	jugador.set("invulnerable", true)
	var mini: Array = []
	if spawner.has_signal("miniboss_spawn"):
		spawner.connect("miniboss_spawn", func(n: Node) -> void: mini.append(n))
	Engine.time_scale = TIME_SCALE_PRUEBA
	var t0 := Time.get_ticks_msec()
	while float(_gs.get("tiempo")) < 4.5 * 60.0 and mini.is_empty():
		if (Time.get_ticks_msec() - t0) / 1000.0 > LIMITE_PARED_S:
			fallos.append("cementerio S4 placa: no se llegó al minuto 4.5 en %.0f s reales" % LIMITE_PARED_S)
			break
		if panel != null and bool(panel.call("esta_abierto")):
			panel.call("aceptar_primera_para_prueba")
		await process_frame
	Engine.time_scale = 1.0
	_exige(not mini.is_empty(), \
			"S4: el miniboss de placa_base no spawnó (minuto 4, semilla fija)")
	if not mini.is_empty():
		var mb: Node = mini[0]
		_exige(mb.is_inside_tree(), "S4: el miniboss no está dentro del árbol de la escena")
		_exige(mb.is_visible_in_tree() and mb.is_processing(), \
				"S4: el miniboss no está activo/visible (visible=%s, procesando=%s)" \
				% [str(mb.is_visible_in_tree()), str(mb.is_processing())])
		_exige(float(mb.get("vida")) > 0.0, "S4: el miniboss tiene vida <= 0")
		_exige(str(mb.get("tipo")) == "ransomware", \
				"S4: el miniboss inesperado es %s" % str(mb.get("tipo")))
		_exige(bool(mb.get("es_elite")), "S4: el miniboss no es élite")
		# Barra de miniboss del HUD (main.gd cablea miniboss_spawn al HUD).
		var hud: Node = main.get_node_or_null("HUD")
		var fila: Node = hud.get_node_or_null("%FilaBoss") if hud != null else null
		_exige(fila != null and fila.is_visible_in_tree(), \
				"S4: la barra de miniboss del HUD no se mostró")
		var barra: ProgressBar = hud.get_node_or_null("%BarraBoss") if hud != null else null
		_exige(barra != null and barra.is_visible_in_tree() and barra.value > 0.0, \
				"S4: la barra de miniboss del HUD no refleja vida (%.1f)" \
				% (barra.value if barra != null else -1.0))
	main.queue_free()
	_gs.set("etapa_solicitada", -1)
	_gs.call("set_state", 0)
	await process_frame

## (Bugfix pantalla de inicio web) El nodo HUD (CanvasLayer de main.tscn) nunca
## se ocultaba: en MENÚ, selección de etapa y resultados sus barras (vida, XP,
## escaneo, infección, bajas, fila de jefe) se dibujaban encima de los textos
## del menú (reporte del usuario: "los textos se superponen"). El HUD solo debe
## ser visible durante la partida (JUGANDO y PAUSA: con el panel de nivel
## abierto el juego está pausado, pero el HUD sigue visible debajo del panel).
## Tras instanciar main.tscn en MENÚ: el HUD y su fila de vida/escaneo NO son
## visibles; al iniciar la partida (JUGANDO) son visibles; al volver al menú
## (volver_al_menu) o al terminar (finalizar -> FIN) se ocultan de nuevo.
func _comprobar_hud_visibilidad() -> void:
	print("-- Bugfix pantalla de inicio: visibilidad del HUD por estado --")
	_gs.call("set_state", 0) # MENU
	_gs.set("etapa_solicitada", -1) # main arranca con el menú, no con etapa fija
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var hud: CanvasLayer = main.get_node_or_null("HUD")
	_exige(hud != null, "main.tscn sin nodo HUD")
	if hud == null:
		main.queue_free()
		_gs.call("set_state", 0)
		await process_frame
		return
	var barra_vida: Control = hud.get_node_or_null("%BarraVida")
	# UI Kit v2 (T2, S5): el escaneo ya no tiene barra (es %% en texto); la
	# segunda barra de referencia es la de infección (segmentada).
	var barra_seg: Control = hud.get_node_or_null("%BarraInfeccion")
	_exige(barra_vida != null and barra_seg != null, "HUD sin %BarraVida/%BarraInfeccion")
	# (a) MENÚ: el HUD y su fila de vida no deben ser visibles (sus
	# barras se dibujaban encima de los textos del menú: el bug reportado).
	_exige(not hud.visible, "en MENÚ el HUD sigue visible (sus barras se dibujan sobre el menú)")
	_exige(not barra_vida.is_visible_in_tree(), "en MENÚ la fila de vida del HUD es visible")
	_exige(not barra_seg.is_visible_in_tree(), "en MENÚ la barra de infección del HUD es visible")
	# (b) JUGANDO: el HUD y sus barras deben ser visibles.
	main.call("elegir_etapa", 0)
	await process_frame
	_exige(bool(_gs.call("jugando")), "elegir_etapa(0) no inició la partida")
	_exige(hud.visible, "en JUGANDO el HUD no es visible")
	_exige(barra_vida.is_visible_in_tree() and barra_seg.is_visible_in_tree(), \
			"en JUGANDO las barras de vida/infección no son visibles")
	# (c) Volver al menú desde la partida: el HUD debe ocularse de nuevo.
	_gs.call("volver_al_menu")
	await process_frame
	_exige(not hud.visible, "volver_al_menu no ocultó el HUD")
	# (d) Fin de partida (estado FIN): el HUD también debe ocultarse.
	main.call("elegir_etapa", 0)
	await process_frame
	_exige(hud.visible, "el HUD no volvió a verse al reiniciar la partida")
	_gs.call("finalizar")
	await process_frame
	_exige(not hud.visible, "finalizar (estado FIN) no ocultó el HUD")
	# Limpieza.
	main.queue_free()
	_gs.set("etapa_solicitada", -1)
	_gs.call("set_state", 0)
	await process_frame

# --- Bugfix cementerio-bugfix-playtest2 (T11, S1-S3): claves crudas en las
# --- pantallas de menú y enemigos que "desaparecen" en la etapa Nube.

const SEMILLA_NUBE := 31415 # semilla fija de la simulación diagnóstica de Nube
## Muertes emitidas por la señal muerta durante la simulación S2 (las acumula
## _cementerio2_on_muerta; al terminar se compara con GameState.bajas).
var _s2_muertes_total := 0
## instance_id de los enemigos que emitieron muerta durante la simulación S2
## (se consume al volver el nodo al pool, para exigir una muerte por salida).
var _s2_muertos := {}

func _comprobar_cementerio2() -> void:
	print("-- Bugfix playtest2 (T11): S1 texto crudo en menús, S2 desapariciones en Nube --")
	await _comprobar_cementerio2_s1()
	await _comprobar_cementerio2_s2()

## (S1) El usuario reportó "arregla la pantalla de inicio": el menú y el boot
## mostraban las CLAVES CRUDAS (GAME_TITLE, MENU_PLAY, ...) porque Godot no
## auto-traduce el text de las escenas. Ningún Label/Button de las escenas UI
## debe quedar con un texto igual a una clave de translations.csv, y el menú
## debe mostrar el título traducido.
func _comprobar_cementerio2_s1() -> void:
	var claves := _cementerio2_claves_traduccion()
	_exige(not claves.is_empty(), "S1: no se pudieron leer las claves de translations/translations.csv")
	if claves.is_empty():
		return
	var escenas: Array[String] = [
			"res://scenes/boot.tscn",
			"res://scenes/ui/menu.tscn",
			"res://scenes/ui/seleccion_etapa.tscn",
			"res://scenes/ui/resultados.tscn",
			"res://scenes/hud.tscn",
			"res://scenes/level_up_panel.tscn",
	]
	for ruta in escenas:
		if not ResourceLoader.exists(ruta):
			fallos.append("S1: falta " + ruta)
			continue
		var nodo: Node = load(ruta).instantiate()
		root.add_child(nodo)
		await process_frame
		_cementerio2_texto_crudo(nodo, ruta, claves)
		if ruta == "res://scenes/ui/menu.tscn":
			# Spot-check del reporte literal del usuario: el título del menú
			# debe ser el texto traducido, no la clave.
			var titulo: Label = nodo.get_node_or_null("%Titulo")
			_exige(titulo != null and titulo.text != "" and titulo.text != "GAME_TITLE" \
					and titulo.text == tr("GAME_TITLE"), \
					"S1: el menú no muestra el título traducido (%s)" \
					% (str(titulo.text) if titulo != null else "sin nodo %Titulo"))
		nodo.queue_free()
		await process_frame

## Claves de translations.csv (primera columna; las claves son tokens simples,
## los campos entrecomillados con comas no afectan al corte por coma).
func _cementerio2_claves_traduccion() -> Dictionary:
	var claves := {}
	var ruta := "res://translations/translations.csv"
	if not FileAccess.file_exists(ruta):
		return claves
	var f := FileAccess.open(ruta, FileAccess.READ)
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

## Recursivo: ningún Label/Button/RichTextLabel con texto igual a una clave.
func _cementerio2_texto_crudo(nodo: Node, ruta: String, claves: Dictionary) -> void:
	var texto := ""
	if nodo is Label:
		texto = (nodo as Label).text
	elif nodo is Button:
		texto = (nodo as Button).text
	elif nodo is RichTextLabel:
		texto = (nodo as RichTextLabel).text
	if texto != "" and claves.has(texto):
		fallos.append("S1: %s nodo '%s' muestra la clave cruda '%s'" % [ruta, nodo.name, texto])
	for h in nodo.get_children():
		_cementerio2_texto_crudo(h, ruta, claves)

## (S2) El usuario reportó "estoy en el nivel 3 y los enemigos desaparecen sin
## haberlos matado". La etapa 3 (Nube) tiene un roster dominado por Popup, cuyo
## ciclo visible/oculto (1.4 s / 0.9 s) es por diseño. Diagnóstico con evidencia:
## simulación de Nube con semilla fija rastreando la población por tipo y todo
## nodo que desaparezca SIN emitir muerta (devuelto al pool, liberado, oculto o
## fuera de rejilla). Se exige:
##   (a) ningún enemigo vuelva al pool sin haber emitido muerta (descarta
##       devoluciones erróneas por densidad/distancia/eventos y reciclado);
##   (b) ningún enemigo no-popup quede fuera de rejilla ni invisible;
##   (c) el ciclo del Popup se observe alternando (es la desaparición reportada);
##   (d) legibilidad: un Popup oculto es un FANTASMA semitransparente (nunca
##       invisible) y cada muerte emite su señal (muertes == GameState.bajas).
## T12/S1: el rastreo se PRE-CONECTA a todas las instancias de los sub-pools
## antes de la simulación (el cableado perezoso en la primera observación
## perdía emisiones de muertes anteriores a la primera muestra del nodo) y la
## simulación es de paso fijo determinista (T12/S3, sin pacing real).
func _comprobar_cementerio2_s2() -> void:
	_gs.call("set_state", 0)
	_gs.set("etapa_solicitada", 2) # etapa 3 de la campaña: Nube
	var main = load("res://scenes/main.tscn").instantiate()
	main.set("semilla_partida", SEMILLA_NUBE)
	main.set("omitir_menu", true)
	# El motor se congela INMEDIATAMENTE (elegir_etapa reanuda el árbol en
	# set_state): cualquier frame del motor antes del paso fijo movería a los
	# enemigos y avanzaría el tiempo con el delta real (pacing) y rompería la
	# reproducibilidad (T12/S3).
	root.add_child(main)
	_sim_congelar()
	await process_frame
	await process_frame
	var jugador: Node = main.get_node_or_null("Jugador")
	var pools: Node = main.get_node_or_null("Enemigos/Pool")
	var spawner: Node = main.get_node_or_null("Spawner")
	var panel: Node = main.get_node_or_null("PanelNivel")
	if jugador == null or pools == null or spawner == null:
		fallos.append("S2: main.tscn sin Jugador/Enemigos/Pool/Spawner")
		_sim_descongelar()
		main.queue_free()
		_gs.set("etapa_solicitada", -1)
		_gs.call("set_state", 0)
		await process_frame
		return
	jugador.set("invulnerable", true)
	var grid = main.get("grid")
	var totales_antes := {}
	for tipo in pools.call("tipos"):
		var sub_antes: Node = pools.get_node_or_null("Pool_" + str(tipo))
		totales_antes[str(tipo)] = int(sub_antes.get("total")) if sub_antes != null else -1
	# --- Arnés de rastreo ---------------------------------------------------
	var en_uso_antes := {} # instance_id -> {"tipo": String, "nodo": Node}
	var devueltos_sin_muerte: Array = []
	var invisibles: Array = []
	var fuera_rejilla: Array = []
	var fantasma_invalido: Array = []
	var pop_max := {}
	var muestras_oculto := 0
	var muestras_visible := 0
	_s2_muertos.clear()
	_s2_muertes_total = 0
	# PRE-CONEXIÓN (T12/S1): la señal muerta se cablea a TODAS las instancias
	# de los sub-pools ANTES de la simulación. El rastreo perezoso anterior
	# (conectar en la primera observación del nodo) perdía emisiones de
	# enemigos que morían antes de su primera muestra (spawn + muerte en el
	# mismo frame): "muertes con señal != bajas" y devoluciones al pool
	# flageladas sin muerte injustamente.
	for tipo_pre in pools.call("tipos"):
		var sub_pre: Node = pools.get_node_or_null("Pool_" + str(tipo_pre))
		if sub_pre == null:
			continue
		var nodos_pre: Array = (sub_pre.get("_libres") as Array).duplicate()
		nodos_pre.append_array(sub_pre.call("nodos_en_uso"))
		for e_pre in nodos_pre:
			e_pre.connect("muerta", _cementerio2_on_muerta.bind(e_pre))
	# Simulación determinista (T12/S3): el motor ya va congelado desde el
	# add_child; los pasos se conducen a mano con PASO_FIJO y el muestreo de
	# uso se toma por lote. El primer frame del motor tras congelar entrega a
	# GameState (ALWAYS) un delta residual del pacing real: se re-zero
	# tiempo/infección (nueva_partida los dejó a 0) para que el paso fijo
	# arranque desde un estado reproducible.
	_gs.set("tiempo", 0.0)
	_gs.set("infeccion", 0.0)
	_sim_recalcular_nodos()
	var t0 := Time.get_ticks_msec()
	var ultimo_seg := -1
	var pasos := 0
	var limite_pasos := 360 * 60 + 600
	while float(_gs.get("tiempo")) < 360.0:
		if (Time.get_ticks_msec() - t0) / 1000.0 > 45.0 or pasos >= limite_pasos:
			fallos.append("S2: la simulación de Nube no llegó a 360 s de juego en 45 s reales")
			break
		if panel != null and bool(panel.call("esta_abierto")):
			panel.call("aceptar_primera_para_prueba")
			paused = true # cerrar_panel_nivel reanuda el árbol; se vuelve a congelar
		if not bool(_gs.call("jugando")):
			break # FIN: la partida ya no avanza
		for i in PASOS_POR_FRAME:
			_sim_paso()
			pasos += 1
			if pasos >= limite_pasos or not bool(_gs.call("jugando")):
				break
		var en_uso := {}
		var pop := {}
		for tipo in pools.call("tipos"):
			var sub: Node = pools.get_node_or_null("Pool_" + str(tipo))
			if sub == null:
				continue
			for e in sub.call("nodos_en_uso"):
				var id: int = e.get_instance_id()
				var tipo_e: String = str(e.get("tipo"))
				en_uso[id] = {"tipo": tipo_e, "nodo": e}
				pop[tipo_e] = int(pop.get(tipo_e, 0)) + 1
				if bool(e.call("esta_muerto")):
					continue # MRIENDO: su muerte ya quedó señalizada
				var sprite: AnimatedSprite2D = e.get("_sprite")
				if sprite != null and not sprite.visible:
					invisibles.append({"tipo": tipo_e, "t": roundf(float(_gs.get("tiempo")))})
				var en_grid: bool = grid != null and grid.consultar_circulo(e.global_position, 1.0).has(e)
				if tipo_e == "popup":
					if en_grid:
						muestras_visible += 1
					else:
						muestras_oculto += 1
						var alfa: float = sprite.modulate.a if sprite != null else -1.0
						if sprite == null or not sprite.visible or alfa > 0.5:
							fantasma_invalido.append({"t": roundf(float(_gs.get("tiempo"))), "alfa": alfa})
				elif not en_grid:
					fuera_rejilla.append({"tipo": tipo_e, "t": roundf(float(_gs.get("tiempo")))})
		# Población por tipo (máximo observado).
		var t_juego: float = float(_gs.get("tiempo"))
		if int(t_juego) != ultimo_seg:
			ultimo_seg = int(t_juego)
			for tipo_p in pop:
				pop_max[tipo_p] = maxi(int(pop_max.get(tipo_p, 0)), int(pop[tipo_p]))
		# Salidas del uso: ¿hubo una muerte que las explique?
		for id_salida in en_uso_antes:
			if en_uso.has(id_salida):
				continue
			if _s2_muertos.has(id_salida):
				_s2_muertos.erase(id_salida) # muerte consumida (nodo reutilizable)
			else:
				devueltos_sin_muerte.append({"tipo": en_uso_antes[id_salida]["tipo"], "t": roundf(t_juego)})
		en_uso_antes = en_uso
		await process_frame
	_sim_descongelar()
	# El pool no cambia de tamaño y ningún nodo en uso fue liberado.
	var totales_ok := true
	for tipo in pools.call("tipos"):
		var sub: Node = pools.get_node_or_null("Pool_" + str(tipo))
		if sub != null and int(sub.get("total")) != int(totales_antes.get(str(tipo), -1)):
			totales_ok = false
	var invalidos := 0
	for id_fin in en_uso_antes:
		if not is_instance_valid(en_uso_antes[id_fin]["nodo"]):
			invalidos += 1
	# --- Reporte de evidencia -----------------------------------------------
	var tipos_spawnidos: Dictionary = spawner.call("tipos_spawnidos")
	print("   S2 nube (semilla %d, %.0f s de juego): población máx por tipo %s"
			% [SEMILLA_NUBE, float(_gs.get("tiempo")), JSON.stringify(pop_max)])
	print("   S2 nube: spawns por tipo %s | muertes con señal %d (bajas registradas %d)"
			% [JSON.stringify(tipos_spawnidos), _s2_muertes_total, int(_gs.get("bajas"))])
	print("   S2 nube: ciclo popup %d muestras oculto / %d visible | sprites invisibles %d | popups ocultos sin fantasma %d | no-popup fuera de rejilla %d | devueltos al pool sin muerta %d"
			% [muestras_oculto, muestras_visible, invisibles.size(), fantasma_invalido.size(), fuera_rejilla.size(), devueltos_sin_muerte.size()])
	# --- Exigencia -------------------------------------------------------------
	_exige(devueltos_sin_muerte.is_empty(), \
			"S2: %d enemigos volvieron al pool SIN emitir muerta (desaparición sin muerte): %s" \
			% [devueltos_sin_muerte.size(), JSON.stringify(devueltos_sin_muerte.slice(0, 6))])
	_exige(fuera_rejilla.is_empty(), \
			"S2: enemigos no-popup aparecieron fuera de la rejilla: %s" % JSON.stringify(fuera_rejilla.slice(0, 6)))
	_exige(invisibles.is_empty(), \
			"S2: %d muestras de enemigo con el sprite invisible (lo que el usuario percibe como 'desaparece'): %s" \
			% [invisibles.size(), JSON.stringify(invisibles.slice(0, 6))])
	_exige(muestras_oculto > 0 and muestras_visible > 0, \
			"S2: el ciclo del Popup no se observó alternando (oculto %d, visible %d)" % [muestras_oculto, muestras_visible])
	_exige(fantasma_invalido.is_empty(), \
			"S2: popups ocultos que no son fantasma semitransparente: %s" % JSON.stringify(fantasma_invalido.slice(0, 6)))
	_exige(_s2_muertes_total == int(_gs.get("bajas")), \
			"S2: muertes con señal %d != bajas registradas %d (muerte silenciosa)" % [_s2_muertes_total, int(_gs.get("bajas"))])
	_exige(totales_ok and invalidos == 0, \
			"S2: el pool cambió de tamaño o liberó nodos durante la simulación")
	# Limpieza.
	main.queue_free()
	_gs.set("etapa_solicitada", -1)
	_gs.call("set_state", 0)
	await process_frame

## Cable de la señal muerta de la simulación S2: acumula el total de muertes y
## marca el nodo (toda devolución al pool debe tener una muerte que la explique).
func _cementerio2_on_muerta(_tipo: String, _pos: Vector2, _es_elite: bool, nodo: Node) -> void:
	_s2_muertes_total += 1
	_s2_muertos[nodo.get_instance_id()] = true

# --- T12 (S1): integridad de la muerte — TODA muerte pasa por morir() ----------

## Regla: toda muerte de enemigo pasa por EnemyBase.morir() -> señal muerta ->
## GameState.registrar_baja() + gemas (grupo "gemas".soltar). La matriz mata
## cada uno de los 6 tipos por cada fuente de daño disponible contra enemigos
## (los 5 modos de arma + los 2 efectos de área de objetos) y exige: señal
## muerta exactamente una vez (con su tipo), +1 baja y +1 gema en la posición
## del enemigo. La Chispa es FX puro (sin daño) y el contacto daña al jugador
## (no a enemigos): ninguna daña enemigos y no entra en la matriz. Además se
## comprueba la idempotencia del doble daño en el mismo frame (una muerte,
## una señal, una baja, una gema) y la ventana spawn + muerte en el mismo
## frame (la que el rastreo perezoso del check perdía).
const FUENTES_DANO_T12: Array = [
	{"nombre": "proyectil", "arma": "res://resources/weapons/ping_exe.tres"},
	{"nombre": "strike", "arma": "res://resources/weapons/sudo_strike.tres"},
	{"nombre": "anillo", "arma": "res://resources/weapons/firewall_dll.tres"},
	{"nombre": "onda", "arma": "res://resources/weapons/pulso_emp.tres"},
	{"nombre": "rayo", "arma": "res://resources/weapons/scan_beam.tres"},
	{"nombre": "dron", "arma": "res://resources/weapons/antivirus_dron.tres"},
	{"nombre": "defrag", "objeto": "defrag"},
	{"nombre": "formatear", "objeto": "formatear"},
]

func _comprobar_integridad_muerte() -> void:
	print("-- T12/S1: integridad de la muerte (señal + baja + gema por fuente) --")
	_gs.call("set_state", 0)
	_gs.set("etapa_solicitada", 0)
	var main = load("res://scenes/main.tscn").instantiate()
	main.set("semilla_partida", SEMILLA_FIJA)
	main.set("omitir_menu", true)
	# El motor se congela INMEDIATAMENTE después de instanciar la escena:
	# elegir_etapa (en _ready) deja la etapa de campaña activa y reanuda el
	# árbol (set_state JUGANDO), así que los frames de calentamiento spawnearían
	# enemigos por densidad mínima y contaminarían el recuento de bajas/gemas
	# (y sus mas_cercano robarían objetivos a los enemigos de prueba).
	root.add_child(main)
	_sim_congelar()
	await process_frame
	await process_frame
	var jugador: Node = main.get_node_or_null("Jugador")
	var spawner: Node = main.get_node_or_null("Spawner")
	var pools: Node = main.get_node_or_null("Enemigos/Pool")
	var grid: Node = main.get_node_or_null("Grid")
	var objetos: Node = main.get_node_or_null("Objetos")
	var gemas_real: Node = main.get_node_or_null("Gemas")
	var arsenal: Node = jugador.get_node_or_null("Arsenal") if jugador != null else null
	if jugador == null or spawner == null or pools == null or grid == null \
			or objetos == null or gemas_real == null or arsenal == null:
		fallos.append("T12: main.tscn sin nodos para la comprobación de integridad")
		_sim_descongelar()
		main.queue_free()
		_gs.set("etapa_solicitada", -1)
		_gs.call("set_state", 0)
		await process_frame
		return
	# Etapa vacía: el spawner no interfiere (sólo existen los enemigos de prueba).
	spawner.call("establecer_etapa", load("res://scripts/systems/stage_data.gd").new())
	jugador.set("invulnerable", true)
	# Los pasos se conducen a mano con _sim_paso (el motor va congelado).
	_sim_recalcular_nodos()
	# (0) Extremo a extremo con la gema real: un enemigo a 100 px (fuera del imán de 42 px)
	# muere por rayo -> el nodo Gemas real gana exactamente una gema.
	var gemas_antes_real: int = (gemas_real.get("_gemas") as Array).size()
	_comprobar_gema_real(arsenal, pools, grid, jugador, gemas_real, gemas_antes_real)
	# La gema real sale del grupo "gemas": su recogida por imán contaminaría el
	# recuento por fuente (el stub de abajo registra cada soltar).
	gemas_real.remove_from_group("gemas")
	var gemas := Node2D.new()
	var stub := GDScript.new()
	stub.source_code = "extends Node2D\nvar soltadas: Array = []\nfunc soltar(pos: Vector2) -> void:\n\tsoltadas.append(pos)\n"
	stub.reload()
	gemas.set_script(stub)
	gemas.add_to_group("gemas")
	root.add_child(gemas)
	# (1) Matriz: 6 tipos × 8 fuentes de daño.
	for tipo in TODOS_ENEMIGOS_FASE3:
		for fuente in FUENTES_DANO_T12:
			_comprobar_muerte_por_fuente(tipo, fuente, jugador, pools, grid, arsenal, objetos, gemas)
	# (2) Doble daño en el mismo frame (idempotencia).
	_comprobar_doble_dano(pools, grid, jugador, arsenal, gemas)
	# Limpieza.
	_sim_descongelar()
	gemas.queue_free()
	gemas_real.add_to_group("gemas")
	main.queue_free()
	_gs.set("etapa_solicitada", -1)
	_gs.call("set_state", 0)
	await process_frame

## Equipa sólo las armas indicadas (al nivel máximo, sin cooldown): dispara en
## el primer tick de física del arsenal.
func _equipar_armas(arsenal: Node, rutas: Array) -> void:
	var armas := []
	for ruta in rutas:
		var data = load(str(ruta))
		armas.append({"data": data, "ruta": str(ruta), "nivel": data.nivel_max(), "cooldown": 0.0})
	arsenal.set("armas", armas)

## (0) Extremo a extremo con la gema real (nodo Gemas de main.tscn, grupo "gemas").
## Fuente: RAYO (beam que apunta exacto, sin abanico de proyectiles) y enemigo
## a 100 px: dentro del rango del rayo (140+) y fuera del imán de gemas (42 px)
## para que la gema soltada no sea recogida durante la comprobación.
func _comprobar_gema_real(arsenal: Node, pools: Node, grid: Node, jugador: Node,
		gemas_real: Node, gemas_antes: int) -> void:
	var sub: Node = pools.get_node_or_null("Pool_gusano")
	if sub == null:
		fallos.append("T12: sin sub-pool de gusano para la gema real")
		return
	var e: Node2D = sub.call("pedir")
	if e == null:
		fallos.append("T12: el sub-pool de gusano está agotado (gema real)")
		return
	var senal: Array = []
	e.connect("muerta", func(t: String, _p: Vector2, _el: bool) -> void: senal.append(t))
	var bajas_antes := int(_gs.get("bajas"))
	var pos: Vector2 = jugador.global_position + Vector2(100.0, 0.0)
	e.call("reset", pos, {"vida": 30.0, "velocidad": 0.0, "dano_contacto": 0.0,
			"grid": grid, "jugador": jugador, "pool": sub})
	_equipar_armas(arsenal, ["res://resources/weapons/scan_beam.tres"])
	var murio := false
	for i in 600:
		_sim_paso()
		if bool(e.call("esta_muerto")):
			murio = true
			break
	_exige(murio, "T12: el gusano de la gema real no murió con rayo")
	_exige(senal.size() == 1, "T12: la gema real: la señal muerta no se emitió (%d veces)" % senal.size())
	_exige(int(_gs.get("bajas")) == bajas_antes + 1, "T12: la gema real: la baja no se registró")
	var gemas_despues: int = (gemas_real.get("_gemas") as Array).size()
	_exige(gemas_despues == gemas_antes + 1, \
			"T12: la muerte no soltó una gema real (%d -> %d)" % [gemas_antes, gemas_despues])
	# La secuencia de muerte termina y el nodo vuelve al pool (sin fugas).
	for i in 60:
		_sim_paso()
	_exige(not (sub.call("nodos_en_uso") as Array).has(e), \
			"T12: el gusano de la gema real no volvió al pool")

## (1) Un tipo de enemigo muerto por una fuente de daño: exige señal muerta
## una vez (con su tipo), +1 baja, +1 gema en la posición del enemigo y el
## retorno del nodo al pool tras la secuencia de muerte.
func _comprobar_muerte_por_fuente(tipo: String, fuente: Dictionary, jugador: Node,
		pools: Node, grid: Node, arsenal: Node, objetos: Node, gemas: Node) -> void:
	var sub: Node = pools.get_node_or_null("Pool_" + tipo)
	if sub == null:
		fallos.append("T12: sin sub-pool para %s" % tipo)
		return
	var e: Node2D = sub.call("pedir")
	if e == null:
		fallos.append("T12: el sub-pool de %s está agotado" % tipo)
		return
	var senal: Array = []
	e.connect("muerta", func(t: String, _p: Vector2, _el: bool) -> void: senal.append(t))
	var bajas_antes := int(_gs.get("bajas"))
	var gems_antes: int = (gemas.get("soltadas") as Array).size()
	# Vida 8 (el ransomware élite parte con x8: 64): la matriz prueba el flujo
	# de muerte por fuente, no el balance (las stats reales las cubre
	# _comprobar_enemigo). Inmóvil (velocidad 0) para posición determinista.
	var pos: Vector2 = jugador.global_position + Vector2(24.0, 0.0)
	e.call("reset", pos, {"vida": 8.0, "velocidad": 0.0, "dano_contacto": 0.0,
			"grid": grid, "jugador": jugador, "pool": sub})
	var weapon: String = str(fuente.get("arma", ""))
	if weapon != "":
		_equipar_armas(arsenal, [weapon])
	var nombre := "%s por %s" % [tipo, str(fuente.get("nombre"))]
	var murio := false
	for i in 900: # 15 s de juego a 60 Hz: presupuesto para cualquier fuente
		var objeto: String = str(fuente.get("objeto", ""))
		if objeto != "" and (objetos.call("activos") as Array).is_empty():
			objetos.call("spawn_item", objeto, jugador.global_position)
		_sim_paso()
		if bool(e.call("esta_muerto")):
			murio = true
			break
	_exige(murio, "T12: %s no murió en 900 pasos" % nombre)
	_exige(senal.size() == 1, "T12: %s: la señal muerta se emitió %d veces (esperaba 1)" % [nombre, senal.size()])
	if senal.size() == 1:
		_exige(str(senal[0]) == tipo, "T12: %s: muerta emitió '%s'" % [nombre, senal[0]])
	_exige(bool(e.call("esta_muerto")), "T12: %s: esta_muerto() == false tras morir" % nombre)
	_exige(int(_gs.get("bajas")) == bajas_antes + 1, \
			"T12: %s: la baja no se registró (+%d)" % [nombre, int(_gs.get("bajas")) - bajas_antes])
	var soltadas: Array = gemas.get("soltadas")
	_exige(soltadas.size() == gems_antes + 1, \
			"T12: %s: no se soltó gema (%d -> %d)" % [nombre, gems_antes, soltadas.size()])
	if soltadas.size() == gems_antes + 1:
		var pos_gema: Vector2 = soltadas[gems_antes]
		_exige(pos_gema.distance_to(pos) < 1.0, \
				"T12: %s: la gema cayó en %s (enemigo en %s)" % [nombre, pos_gema, pos])
	# El nodo vuelve al pool tras la secuencia de muerte (sin fugas).
	for i in 60:
		_sim_paso()
	_exige(not (sub.call("nodos_en_uso") as Array).has(e), \
			"T12: %s: el nodo no volvió al pool" % nombre)

## (2) Doble daño en el mismo frame: el flujo de muerte es idempotente — una
## muerte, una señal, una baja y una gema, aunque el enemigo reciba varios
## daños antes de que nadie lo observe (ventana del race del rastreo perezoso).
func _comprobar_doble_dano(pools: Node, grid: Node, jugador: Node,
		arsenal: Node, gemas: Node) -> void:
	var sub: Node = pools.get_node_or_null("Pool_gusano")
	if sub == null:
		fallos.append("T12: sin sub-pool de gusano para el doble daño")
		return
	# (a) Dos daños letales consecutivos sin ningún tick del motor en medio.
	var e: Node2D = sub.call("pedir")
	if e == null:
		fallos.append("T12: el sub-pool de gusano está agotado (doble daño a)")
		return
	var senal_a: Array = []
	e.connect("muerta", func(t: String, _p: Vector2, _el: bool) -> void: senal_a.append(t))
	var bajas_antes := int(_gs.get("bajas"))
	var gems_antes: int = (gemas.get("soltadas") as Array).size()
	e.call("reset", jugador.global_position + Vector2(24.0, 0.0), {"vida": 30.0,
			"velocidad": 0.0, "dano_contacto": 0.0, "grid": grid, "jugador": jugador, "pool": sub})
	var r1: bool = bool(e.call("recibir_dano", 1000.0))
	var r2: bool = bool(e.call("recibir_dano", 1000.0))
	_exige(r1, "T12 doble daño: el primer daño letal no devolvió true")
	_exige(not r2, "T12 doble daño: el segundo daño letal devolvió true (no es idempotente)")
	_exige(senal_a.size() == 1, "T12 doble daño: la señal se emitió %d veces (esperaba 1)" % senal_a.size())
	_exige(int(_gs.get("bajas")) == bajas_antes + 1, "T12 doble daño: la baja no se registró")
	_exige((gemas.get("soltadas") as Array).size() == gems_antes + 1, "T12 doble daño: no se soltó gema")
	# (b) morir() repetido tras la muerte: ninguna segunda señal.
	e.call("morir")
	_exige(senal_a.size() == 1, "T12 doble daño: morir() repetido emitió otra señal")
	for i in 60:
		_sim_paso()
	# (c) Spawn + muerte en el mismo frame: la ventana en que el rastreo
	# perezoso del check perdía señales (muerte antes de cualquier observe
	# del nodo). Señal, baja y gema se emiten sin un solo frame de por medio.
	var e2: Node2D = sub.call("pedir")
	if e2 == null:
		fallos.append("T12: el sub-pool de gusano está agotado (doble daño c)")
		return
	var senal_c: Array = []
	e2.connect("muerta", func(t: String, _p: Vector2, _el: bool) -> void: senal_c.append(t))
	var bajas_c := int(_gs.get("bajas"))
	var gems_c: int = (gemas.get("soltadas") as Array).size()
	e2.call("reset", jugador.global_position + Vector2(24.0, 0.0), {"vida": 30.0,
			"velocidad": 0.0, "dano_contacto": 0.0, "grid": grid, "jugador": jugador, "pool": sub})
	e2.call("recibir_dano", 1000.0) # sin _sim_paso en medio: mismo frame
	_exige(senal_c.size() == 1, "T12 doble daño: spawn+muerte en el mismo frame no emitió señal (%d)" % senal_c.size())
	_exige(int(_gs.get("bajas")) == bajas_c + 1, "T12 doble daño: spawn+muerte en el mismo frame no registró baja")
	_exige((gemas.get("soltadas") as Array).size() == gems_c + 1, "T12 doble daño: spawn+muerte en el mismo frame no soltó gema")
	for i in 60:
		_sim_paso()
	# (d) Dos armas de anillo en el mismo tick de física: la primera mata y la
	# segunda encuentra al enemigo fuera de la rejilla (no hay doble muerte).
	var e3: Node2D = sub.call("pedir")
	if e3 == null:
		fallos.append("T12: el sub-pool de gusano está agotado (doble daño d)")
		return
	var senal_d: Array = []
	e3.connect("muerta", func(t: String, _p: Vector2, _el: bool) -> void: senal_d.append(t))
	var bajas_d := int(_gs.get("bajas"))
	var gems_d: int = (gemas.get("soltadas") as Array).size()
	e3.call("reset", jugador.global_position + Vector2(24.0, 0.0), {"vida": 10.0,
			"velocidad": 0.0, "dano_contacto": 0.0, "grid": grid, "jugador": jugador, "pool": sub})
	_equipar_armas(arsenal, ["res://resources/weapons/firewall_dll.tres", \
			"res://resources/weapons/great_firewall.tres"])
	arsenal.call("_physics_process", PASO_FIJO) # un solo tick: disparan las dos
	_exige(senal_d.size() == 1, "T12 doble daño: dos anillos en el mismo tick produjeron %d muertes (esperaba 1)" % senal_d.size())
	_exige(int(_gs.get("bajas")) == bajas_d + 1, "T12 doble daño: dos anillos en el mismo tick no registraron una baja")
	_exige((gemas.get("soltadas") as Array).size() == gems_d + 1, "T12 doble daño: dos anillos en el mismo tick soltaron más de una gema")
	for i in 60:
		_sim_paso()

## (S4) Reproducción en la escena real: etapa núcleo con semilla fija — el jefe
## Kernel Corrupto del minuto 7 debe spawnar y ACTIVARSE de verdad (nodo dentro
## del árbol, activo y visible, vida > 0) y la barra de jefe del HUD mostrarse.
func _comprobar_cementerio_s4_nucleo() -> void:
	_gs.call("set_state", 0)
	_gs.set("etapa_solicitada", 4) # núcleo: main lo lee al arrancar
	var main = load("res://scenes/main.tscn").instantiate()
	main.set("semilla_partida", SEMILLA_FIJA)
	main.set("omitir_menu", true)
	root.add_child(main)
	await process_frame
	await process_frame
	var jugador: Node = main.get_node_or_null("Jugador")
	var spawner: Node = main.get_node_or_null("Spawner")
	var panel: Node = main.get_node_or_null("PanelNivel")
	if jugador == null or spawner == null:
		fallos.append("cementerio S4 núcleo: main.tscn sin Jugador/Spawner")
		main.queue_free()
		_gs.set("etapa_solicitada", -1)
		_gs.call("set_state", 0)
		await process_frame
		return
	jugador.set("invulnerable", true)
	var jefes: Array = []
	if spawner.has_signal("jefe_spawn"):
		spawner.connect("jefe_spawn", func(n: Node) -> void: jefes.append(n))
	Engine.time_scale = TIME_SCALE_PRUEBA
	var t0 := Time.get_ticks_msec()
	while float(_gs.get("tiempo")) < 7.5 * 60.0 and jefes.is_empty():
		if (Time.get_ticks_msec() - t0) / 1000.0 > LIMITE_PARED_S:
			fallos.append("cementerio S4 núcleo: no se llegó al minuto 7.5 en %.0f s reales" % LIMITE_PARED_S)
			break
		if panel != null and bool(panel.call("esta_abierto")):
			panel.call("aceptar_primera_para_prueba")
		await process_frame
	Engine.time_scale = 1.0
	_exige(not jefes.is_empty(), \
			"S4: el jefe Kernel Corrupto no spawnó (minuto 7 de núcleo, semilla fija)")
	if not jefes.is_empty():
		var jefe: Node = jefes[0]
		_exige(jefe.is_inside_tree(), "S4: el jefe no está dentro del árbol de la escena")
		_exige(jefe.is_visible_in_tree() and jefe.is_processing(), \
				"S4: el jefe no está activo/visible (visible=%s, procesando=%s)" \
				% [str(jefe.is_visible_in_tree()), str(jefe.is_processing())])
		_exige(float(jefe.get("vida")) > 0.0, "S4: el jefe tiene vida <= 0")
		_exige(float(jefe.get("vida_max")) > 0.0, "S4: el jefe tiene vida_max <= 0")
		# Barra de jefe del HUD (main.gd cablea jefe_spawn al HUD).
		var hud: Node = main.get_node_or_null("HUD")
		var fila: Node = hud.get_node_or_null("%FilaBoss") if hud != null else null
		_exige(fila != null and fila.is_visible_in_tree(), \
				"S4: la barra de jefe del HUD no se mostró")
		var barra: ProgressBar = hud.get_node_or_null("%BarraBoss") if hud != null else null
		_exige(barra != null and barra.is_visible_in_tree() and barra.value > 0.0, \
				"S4: la barra de jefe del HUD no refleja vida (%.1f)" \
				% (barra.value if barra != null else -1.0))
	main.queue_free()
	_gs.set("etapa_solicitada", -1)
	_gs.call("set_state", 0)
	await process_frame
