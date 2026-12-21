extends SceneTree
## Probe: instancia el menú y vuelca visibilidad/tamaño de sus nodos.

func _initialize() -> void:
	var scene := load("res://scenes/ui/menu.tscn")
	if scene == null:
		print("PROBE: scene null")
		quit()
		return
	var menu: Node = scene.instantiate()
	root.add_child(menu)
	print("PROBE: menu visible=", menu.visible, " hijos=", menu.get_child_count())
	await _frames(30)
	var col: Node = menu.get_node_or_null("Margen/Scroll/Column")
	if col == null:
		print("PROBE: sin Margen/Scroll/Column; hijos=", menu.get_child_count())
	else:
		for c in col.get_children():
			print("PROBE: %s vis=%s size=%s text=%s" % [
				c.name, c.visible,
				(c as Control).size if c is Control else Vector2.ZERO,
				(c.get("text") if c is Label else "")])
	quit()

func _frames(n: int) -> void:
	for i in n:
		await process_frame