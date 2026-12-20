extends SceneTree
## Capturas de pantalla en varias resoluciones (herramienta de verificación
## visual): instancia cada pantalla clave, espera frames y guarda el
## viewport a PNG en /tmp/captures/. Uso: godot --path . -s tools/capture_screens.gd

const RESOLUCIONES: Array = [
	Vector2i(1280, 720), Vector2i(390, 844), Vector2i(844, 390), Vector2i(768, 1024),
]

var _n := 0

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/captures")
	for res in RESOLUCIONES:
		root.size = res
		await process_frame
		await _capturar(res, "menu", func(_m): pass)
		await _capturar(res, "stage_select", func(_m): pass)
		await _capturar(res, "shop_panel", func(_m): pass)
		await _capturar(res, "character_select", func(_m): pass)
		await _capturar(res, "achievements_panel", func(_m): pass)
		await _capturar(res, "run_hud", _preparar_run)
		await _capturar(res, "level_panel", _preparar_level)
	print("CAPTURAS: %d archivos en /tmp/captures/" % _n)
	quit()

func _preparar_run(main: Node) -> void:
	main.set("skip_menu", true)
	main.set("stage_index", 0)

func _preparar_level(main: Node) -> void:
	main.set("skip_menu", true)
	main.set("stage_index", 0)
	await process_frame
	var gs: Node = root.get_node_or_null("GameState")
	for i in 6:
		gs.call("gain_xp", 40)
	await process_frame

func _capturar(res: Vector2, nombre: String, prep: Callable) -> void:
	if nombre == "run_hud" or nombre == "level_panel":
		var main = load("res://scenes/main.tscn").instantiate()
		root.add_child(main)
		prep.call(main)
		await create_timer(1.2).timeout
		_guardar(res, nombre)
		main.queue_free()
		await process_frame
	else:
		var rutas := {
			"menu": "res://scenes/ui/menu.tscn",
			"stage_select": "res://scenes/ui/stage_select.tscn",
			"shop_panel": "res://scenes/ui/shop_panel.tscn",
			"character_select": "res://scenes/ui/character_select.tscn",
			"achievements_panel": "res://scenes/ui/achievements_panel.tscn",
		}
		var panel = load(rutas[nombre]).instantiate()
		root.add_child(panel)
		await create_timer(0.4).timeout
		_guardar(res, nombre)
		panel.queue_free()
		await process_frame

func _guardar(res: Vector2, nombre: String) -> void:
	var img: Image = root.get_viewport().get_texture().get_image()
	var ruta := "/tmp/captures/%s_%dx%d.png" % [nombre, int(res.x), int(res.y)]
	img.save_png(ruta)
	_n += 1
	print("captura: %s (%dx%d, %dx%d px)" % [ruta, int(res.x), int(res.y), img.get_width(), img.get_height()])
