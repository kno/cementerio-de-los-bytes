extends SceneTree
## Comprobación de layout UI multirresolución (T14, S1-S4).
## Para cada resolución: (a) ningún Control sale del viewport;
## (b) los botones del menú no se mueven durante el efecto de escritura;
## (c) en el panel de nivel, hacer scroll no mueve los botones;
## (d) el HUD ocupa menos del 25 % del alto del viewport.

const RESOLUCIONES := [
	Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080),
	Vector2i(390, 844), Vector2i(844, 390), Vector2i(768, 1024),
]

var fallos := 0

func _initialize() -> void:
	for res in RESOLUCIONES:
		root.size = res
		await process_frame
		await _comprobar_menu(res)
		await _comprobar_panel(res)
		await _comprobar_hud(res)
		await _comprobar_shop(res)
		await _comprobar_chars(res)
		await _comprobar_ach(res)
	if fallos == 0:
		print("LAYOUT OK: %d resoluciones sin fallos" % RESOLUCIONES.size())
	else:
		print("LAYOUT FALLIDO: %d fallos" % fallos)
	quit(1 if fallos > 0 else 0)

func _exige(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: %s" % msg)

func _viewport_rect() -> Rect2:
	return root.get_viewport().get_visible_rect()

func _controles_fuera(node: Node, vr: Rect2) -> Array:
	var fuera: Array = []
	var pila: Array = [node]
	while not pila.is_empty():
		var n: Node = pila.pop_back()
		if n is Control and n.is_visible_in_tree():
			var r: Rect2 = (n as Control).get_global_rect()
			var dentro := r.position.x >= vr.position.x and r.end.x <= vr.end.x \
					and r.position.y >= vr.position.y and r.end.y <= vr.end.y
			if not dentro:
				fuera.append("%s@%s" % [n.name, str(r)])
		for h in n.get_children():
			pila.append(h)
	return fuera

func _comprobar_menu(res: Vector2) -> void:
	var menu = load("res://scenes/ui/menu.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	await process_frame
	var vr := _viewport_rect()
	var fuera := _controles_fuera(menu, vr)
	_exige(fuera.is_empty(), "menu %s: controles fuera del viewport: %s" % [str(res), str(fuera)])
	var play: Button = menu.get_node_or_null("%PlayButton")
	_exige(play != null, "menu %s: sin %PlayButton" % str(res))
	if play == null:
		menu.queue_free()
		await process_frame
		return
	var y0 := play.global_position.y
	await create_timer(0.6).timeout
	var y1 := play.global_position.y
	_exige(is_equal_approx(y0, y1), "menu %s: el botón se movió con la consola (%.1f -> %.1f)" % [str(res), y0, y1])
	menu.queue_free()
	await process_frame

func _comprobar_panel(res: Vector2) -> void:
	var panel = load("res://scenes/level_up_panel.tscn").instantiate()
	root.add_child(panel)
	await process_frame
	for m in ["open", "_open", "show_panel"]:
		if panel.has_method(m):
			panel.call(m)
			break
	await process_frame
	await process_frame
	var vr := _viewport_rect()
	var fuera := _controles_fuera(panel, vr)
	_exige(fuera.is_empty(), "panel %s: controles fuera del viewport: %s" % [str(res), str(fuera)])
	var scroll: ScrollContainer = null
	var retry: Button = panel.get_node_or_null("%ButtonRetry")
	var pila: Array = [panel]
	while not pila.is_empty():
		var n: Node = pila.pop_back()
		if n is ScrollContainer:
			scroll = n
		for h in n.get_children():
			pila.append(h)
	if scroll != null and retry != null:
		var y0 := retry.global_position.y
		scroll.get_v_scrollbar().value = scroll.get_v_scrollbar().max_value
		await process_frame
		var y1 := retry.global_position.y
		_exige(is_equal_approx(y0, y1), "panel %s: el botón se movió con el scroll (%.1f -> %.1f)" % [str(res), y0, y1])
	panel.queue_free()
	await process_frame

func _comprobar_hud(res: Vector2) -> void:
	var hud = load("res://scenes/hud.tscn").instantiate()
	root.add_child(hud)
	await process_frame
	var vr := _viewport_rect()
	var fuera := _controles_fuera(hud, vr)
	_exige(fuera.is_empty(), "hud %s: controles fuera del viewport: %s" % [str(res), str(fuera)])
	var col: Node = hud.get_node_or_null("Margen/Column")
	if col != null:
		var alto := (col as Control).get_combined_minimum_size().y
		_exige(alto < vr.size.y * 0.25, "hud %s: ocupa %.0f%% del alto" % [str(res), alto / vr.size.y * 100.0])
	hud.queue_free()
	await process_frame


func _comprobar_shop(res: Vector2) -> void:
	var panel = load("res://scenes/ui/shop_panel.tscn").instantiate()
	root.add_child(panel)
	await process_frame
	await process_frame
	var vr := _viewport_rect()
	var fuera := _controles_fuera(panel, vr)
	_exige(fuera.is_empty(), "shop %s: controles fuera del viewport: %s" % [str(res), str(fuera)])
	panel.queue_free()
	await process_frame


func _comprobar_chars(res: Vector2) -> void:
	var panel = load("res://scenes/ui/character_select.tscn").instantiate()
	root.add_child(panel)
	await process_frame
	await process_frame
	var vr := _viewport_rect()
	var fuera := _controles_fuera(panel, vr)
	_exige(fuera.is_empty(), "chars %s: controles fuera del viewport: %s" % [str(res), str(fuera)])
	panel.queue_free()
	await process_frame


func _comprobar_ach(res: Vector2) -> void:
	var panel = load("res://scenes/ui/achievements_panel.tscn").instantiate()
	root.add_child(panel)
	await process_frame
	await process_frame
	var vr := _viewport_rect()
	var fuera := _controles_fuera(panel, vr)
	_exige(fuera.is_empty(), "ach %s: controles fuera del viewport: %s" % [str(res), str(fuera)])
	panel.queue_free()
	await process_frame
