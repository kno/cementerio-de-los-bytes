extends SceneTree
## Comprobación de layout UI multirresolución (T14, S1-S4).
## Para cada resolución: (a) ningún Control sale del viewport (el menú del
## mock ya no tiene ScrollContainer — nunca puede mostrar scrollbars —: su
## Column se escala de forma uniforme (fit-scale de menu.gd) y se exige que
## su tamaño visual (min * s) quepa en el viewport; la tienda (Fase 4)
## adopta el mismo contrato SIN scroll: sin ScrollContainer, carcasa centrada
## dentro del viewport, 4 cards visibles y alto minimo <= 300 px (presupuesto
## del canvas de 320 px); personajes y logros conservan el contrato relajado
## scrollable: su carcasa y su ScrollContainer caben en el viewport y el
## contenido desplazable vive dentro del scroll, sin exigir que quepa);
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

## Contrato relajado para los paneles scrollables de Fase 4 (personajes,
## logros), el mismo que adopta el menú en _comprobar_menu: la
## carcasa del panel (PanelContainer) y su ScrollContainer deben caber en el
## viewport; el contenido desplazable vive dentro del ScrollContainer y no se
## exige que quepa (Godot dimensiona los hijos del scroll al contenido y el
## desplazamiento es solo de render, sin recortar sus rects).
func _comprobar_contrato_scrollado(panel: Node, res: Vector2, etiqueta: String) -> void:
	var vr := _viewport_rect()
	var scroll: ScrollContainer = null
	var pila: Array = [panel]
	while not pila.is_empty():
		var n: Node = pila.pop_back()
		if n is ScrollContainer and scroll == null:
			scroll = n
		for h in n.get_children():
			pila.append(h)
	if scroll == null:
		_exige(false, "%s %s: sin ScrollContainer" % [etiqueta, str(res)])
		return
	# La carcasa es el primer PanelContainer ancestro de la zona de scroll.
	var carcasa: Control = null
	var ancestro: Node = scroll.get_parent()
	while ancestro != null:
		if ancestro is PanelContainer:
			carcasa = ancestro
			break
		ancestro = ancestro.get_parent()
	if carcasa == null:
		_exige(false, "%s %s: el ScrollContainer no está dentro de un PanelContainer (carcasa)" % [etiqueta, str(res)])
	else:
		var rc: Rect2 = carcasa.get_global_rect()
		_exige(rc.position.x >= vr.position.x and rc.end.x <= vr.end.x \
				and rc.position.y >= vr.position.y and rc.end.y <= vr.end.y, \
				"%s %s: la carcasa del panel no cabe en el viewport (%s fuera de %s)" % [etiqueta, str(res), str(rc), str(vr)])
	var rs: Rect2 = scroll.get_global_rect()
	_exige(rs.position.x >= vr.position.x and rs.end.x <= vr.end.x \
			and rs.position.y >= vr.position.y and rs.end.y <= vr.end.y, \
			"%s %s: el ScrollContainer no cabe en el viewport (%s fuera de %s)" % [etiqueta, str(res), str(rs), str(vr)])
	# El contenido desplazable (la lista) vive dentro del ScrollContainer.
	var lista: VBoxContainer = null
	for h in scroll.get_children():
		if h is VBoxContainer:
			lista = h
	_exige(lista != null, "%s %s: el contenido desplazable no vive dentro del ScrollContainer" % [etiqueta, str(res)])
	if lista != null:
		_exige(lista.get_child_count() > 0, "%s %s: la lista desplazable está vacía" % [etiqueta, str(res)])

func _comprobar_menu(res: Vector2) -> void:
	var menu = load("res://scenes/ui/menu.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	await process_frame
	var vr := _viewport_rect()
	# Contrato del menú sin scroll (fit-scale): el menú no tiene
	# ScrollContainer (nunca puede mostrar scrollbars); menu.gd escala la
	# Column de forma uniforme (s = min(1, vis_h/min_h, vis_w/min_w), con
	# guarda >= 0.5) para que su tamaño visual (min * s) quepa en el
	# viewport en toda resolución. s se recalcula aquí con la misma fórmula
	# (tolerancia 0.05 px: ruido de coma flotante en min * s).
	var col := menu.get_node_or_null("Margen/Column") as Control
	_exige(col != null, "menu %s: sin Margen/Column" % str(res))
	if col == null:
		menu.queue_free()
		await process_frame
		return
	var m := col.get_combined_minimum_size()
	var s := 1.0
	if m.y > 0.0:
		s = minf(s, vr.size.y / m.y)
	if m.x > 0.0:
		s = minf(s, vr.size.x / m.x)
	s = clampf(s, 0.5, 1.0)
	var visual := m * s
	var rp: Vector2 = col.get_global_rect().position
	_exige(rp.x >= vr.position.x - 0.05 and rp.x + visual.x <= vr.end.x + 0.05 \
			and rp.y >= vr.position.y - 0.05 and rp.y + visual.y <= vr.end.y + 0.05, \
			"menu %s: Column escalada %s (s=%.3f) no cabe en el viewport %s" % [str(res), str(visual), s, str(vr)])
	var play: Button = menu.get_node_or_null("%PlayButton")
	_exige(play != null, "menu %s: sin %%PlayButton" % str(res))
	if play == null:
		menu.queue_free()
		await process_frame
		return
	var y0 := play.global_position.y
	await create_timer(0.6).timeout
	var y1 := play.global_position.y
	_exige(is_equal_approx(y0, y1), "menu %s: el botón se movió con la consola (%f -> %f)" % [str(res), y0, y1])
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
	_comprobar_contrato_sinscroll(panel, res, "shop")
	panel.queue_free()
	await process_frame

## Contrato SIN scroll de la tienda (requisito del usuario: "la tienda debe
## mostrarse toda de una, sin scroll"; misma filosofía que el contrato sin
## scrollbars del menú, commit 568a13f): el panel NO debe contener ningún
## ScrollContainer (nunca puede mostrar scrollbars), la carcasa (el
## PanelContainer centrado por el CenterContainer) debe caber en el viewport
## en toda resolución, las 4 cards de mejora deben existir y el alto minimo
## de la carcasa debe quedarse dentro del presupuesto del canvas de 320 px
## (<= 300 px; 289 px medidos) para que la lista entera se vea de una.
func _comprobar_contrato_sinscroll(panel: Node, res: Vector2, etiqueta: String) -> void:
	var vr := _viewport_rect()
	var scroll: ScrollContainer = null
	var shells: Array = []
	var cards: Array = []
	var pila: Array = [panel]
	while not pila.is_empty():
		var n: Node = pila.pop_back()
		if n is ScrollContainer:
			scroll = n
		if n is PanelContainer:
			if n.get_parent() is CenterContainer:
				shells.append(n)
			else:
				cards.append(n)
		for h in n.get_children():
			pila.append(h)
	_exige(scroll == null, "%s %s: el panel sin scroll no debe contener ScrollContainer" % [etiqueta, str(res)])
	_exige(shells.size() == 1, "%s %s: se esperaba una carcasa (PanelContainer centrado), hay %d" % [etiqueta, str(res), shells.size()])
	_exige(cards.size() == 4, "%s %s: se esperan 4 cards de tienda, hay %d" % [etiqueta, str(res), cards.size()])
	if shells.size() == 1:
		var carcasa: Control = shells[0]
		var rc: Rect2 = carcasa.get_global_rect()
		_exige(rc.position.x >= vr.position.x and rc.end.x <= vr.end.x \
				and rc.position.y >= vr.position.y and rc.end.y <= vr.end.y, \
				"%s %s: la carcasa del panel no cabe en el viewport (%s fuera de %s)" % [etiqueta, str(res), str(rc), str(vr)])
		var alto := carcasa.get_combined_minimum_size().y
		_exige(alto <= 300.0, "%s %s: la carcasa mide %.0f px de alto minimo (> 300 px del presupuesto del canvas de 320 px)" % [etiqueta, str(res), alto])


func _comprobar_chars(res: Vector2) -> void:
	var panel = load("res://scenes/ui/character_select.tscn").instantiate()
	root.add_child(panel)
	await process_frame
	await process_frame
	_comprobar_contrato_scrollado(panel, res, "chars")
	panel.queue_free()
	await process_frame


func _comprobar_ach(res: Vector2) -> void:
	var panel = load("res://scenes/ui/achievements_panel.tscn").instantiate()
	root.add_child(panel)
	await process_frame
	await process_frame
	_comprobar_contrato_scrollado(panel, res, "ach")
	panel.queue_free()
	await process_frame
