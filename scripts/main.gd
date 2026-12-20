extends Node2D
## Escena principal (T7, S8): recibe la stage y gestiona el flujo completo de
## campaña: menú → selección de stage → run → victoria/derrota con
## results. El background TileMap y el parallax los construye la StageData de la
## stage activa; el spawner lee su tabla de oleadas (scripts/systems/spawner.gd).
##
## Ganchos de prueba (tools/check_project.gd): `seed_run` fija y
## `skip_menu` (iniciar la run directamente sin pasar por los menús).

const RUTA_MENU := "res://scenes/ui/menu.tscn"
const RUTA_SELECCION := "res://scenes/ui/stage_select.tscn"
const RUTA_RESULTADOS := "res://scenes/ui/results.tscn"
## Cripto-bits de bonus por victoria (los de élites/ransomware los suma el
## spawner durante la run; la tienda es fase 4).
const CRIPTO_VICTORIA := 25
const CRIPTO_VICTORIA_JEFE := 100

var grid: SpatialGrid
## Semilla forzada de la run (pruebas deterministas, ver
## tools/check_project.gd); -1 = seed aleatoria por run (juego real).
var run_seed := -1
## Índice de stage de esta run (lo usa skip_menu y las pruebas).
var stage_index := 0
## true = iniciar la run directamente, sin menú (gancho de pruebas).
var skip_menu := false

var _pool_enemys: EnemyPools
var _projectiles: NodePool
var _waves: NodePool
var _sparks: NodePool
var _spawner: Node
var _player: CharacterBody2D
var _gems: Node2D
var _items: Node2D
var _hud: CanvasLayer
var _flujo: CanvasLayer
var _stage: StageData
var _crypto_run := 0
var _results_mostrados := false

func _ready() -> void:
	_build_parallax()
	grid = $Grid
	_pool_enemys = $"Enemigos/Pool"
	_projectiles = $Proyectiles
	_waves = $Ondas
	_sparks = $Chispas
	_spawner = $Spawner
	_player = $Jugador
	_gems = $Gemas
	_items = $Objetos
	_hud = $HUD
	_flujo = $Flujo
	# Cableado entre sistemas (todo ya está pre-instanciado por los pools).
	_player.configurar(grid, _projectiles, _waves, _sparks)
	_spawner.configurar(_pool_enemys, grid, _player)
	_gems.configurar(_player)
	_items.configurar(_player, grid)
	_player.player_muerto.connect(_finalizar.bind(false))
	_spawner.miniboss_spawn.connect(_on_miniboss_spawn)
	_spawner.boss_spawn.connect(_on_boss_spawn)
	_spawner.crypto_gained.connect(_on_crypto_ganado)
	_spawner.event_notice.connect(_on_event_notice)
	if skip_menu or GameState.stage_solicitada >= 0:
		# Arranque directo (pruebas con skip_menu, o retry/siguiente stage
		# después de recargar la escena).
		var index := GameState.stage_solicitada if GameState.stage_solicitada >= 0 else stage_index
		choose_stage(index)
	else:
		_show_menu()

## Condición de victoria: el scan llega a 100 % (o el boss muere, vía
## señal boss_dead del spawner).
func _process(_delta: float) -> void:
	_seguir_background()
	if GameState.jugando() and GameState.progress_scan() >= 1.0:
		_finalizar(true)

# --- Flujo de menús (S8) -------------------------------------------------------

func _show_menu() -> void:
	GameState.volver_al_menu()
	GameState.stage_solicitada = -1
	_limpiar_flujo()
	AudioManager.play_menu_music(0.6)
	var menu = load(RUTA_MENU).instantiate()
	_flujo.add_child(menu)
	menu.jugar_solicitado.connect(_show_character_select)
	menu.shop_solicitado.connect(_show_shop)
	menu.logros_solicitado.connect(_show_achievements)
	menu.salir_solicitado.connect(func() -> void: get_tree().quit())
	# Opciones: placeholder hasta la fase 6 (el menú muestra un notice propio).

func _show_seleccion() -> void:
	_limpiar_flujo()
	var seleccion = load(RUTA_SELECCION).instantiate()
	_flujo.add_child(seleccion)
	seleccion.stage_chosen.connect(choose_stage)
	seleccion.volver_solicitado.connect(_show_menu)

## Inicia la run de la stage `index` (lo llama la selección, el arranque
## directo o los buttons de results tras recargar).
func choose_stage(index: int) -> void:
	_limpiar_flujo()
	stage_index = clampi(index, 0, Stages.cantidad() - 1)
	_stage = Stages.fetch(stage_index)
	if _stage == null:
		push_error("main: stage inválida %d" % index)
		_show_menu()
		return
	_build_background(_stage)
	GameState.run_duration = _stage.duracion_segundos
	GameState.new_run(run_seed)
	_spawner.set_stage(_stage)
	_crypto_run = 0
	_results_mostrados = false
	AudioManager.play_game_music(0.6)

func _limpiar_flujo() -> void:
	for h in _flujo.get_children():
		_flujo.remove_child(h)
		h.queue_free()

# --- Partida: boss, miniboss y crypto-bits -------------------------------------

func _on_crypto_ganado(cantidad: int) -> void:
	_crypto_run += cantidad

## Notice de event guionizado (T8, S3): banner accesible en el HUD + sfx y
## ducking de música (el efecto mecánico/visual lo aplica el propio event).
func _on_event_notice(clave: String) -> void:
	if _hud != null:
		_hud.display_event_notice(clave)
	AudioManager.play_sfx("event_notice", 5)
	AudioManager.duck(-8.0, 0.1, 0.5, 0.8)

func _on_miniboss_spawn(node: Node2D) -> void:
	if _hud != null:
		_hud.show_boss(tr(str(node.name_clave)), node)
		if node.has_signal("death"):
			node.death.connect(_on_miniboss_death)

func _on_miniboss_death(_type: String, _pos: Vector2, _es_elite: bool) -> void:
	if _hud != null:
		_hud.hide_boss()

func _on_boss_spawn(node: Node2D) -> void:
	if _hud != null:
		_hud.show_boss(tr("BOSS_KERNEL_CORRUPT"), node)
	node.boss_dead.connect(_on_boss_dead)

## El boss muerto termina la stage en victoria (sólo el núcleo lo has).
func _on_boss_dead(_posicion: Vector2) -> void:
	if _hud != null:
		_hud.hide_boss()
	_finalizar(true)

# --- Final de run y results ----------------------------------------------

## Victoria (scan 100 % o boss muerto) o derrota (player muerto): guarda
## el progreso y muestra la pantalla de results con estadísticas.
func _finalizar(gano: bool) -> void:
	if not GameState.jugando() or _results_mostrados:
		return
	_results_mostrados = true
	GameState.finalizar()
	# Phase 4 T18: achievements evaluated over the run context.
	var no_dano: bool = _player != null and \
			float(_player.get("health")) >= float(_player.get("max_health"))
	SaveManager.evaluar_logros({
		"kills": GameState.kills, "time": GameState.time, "victoria": gano,
		"stage": stage_index, "crypto_run": _crypto_run, "no_damage": no_dano,
	})
	AudioManager.stop_music(0.8)
	AudioManager.play_sfx("confirm" if gano else "dano", 5)
	UIManager.vibrate(140)
	_guardar_progreso(gano)
	_show_results(gano)

func _guardar_progreso(gano: bool) -> void:
	var bonus := 0
	if gano:
		bonus = CRIPTO_VICTORIA_JEFE if (_stage != null and _stage.has_boss()) else CRIPTO_VICTORIA
	SaveManager.add_crypto_bits(_crypto_run + bonus)
	if gano and stage_index + 1 < Stages.cantidad():
		SaveManager.unlock_stage(stage_index + 1)
	SaveManager.register_result(stage_index, {
		"kills": GameState.kills,
		"time_sec": GameState.time,
		"level": GameState.level,
		"victoria": gano,
		"crypto": _crypto_run + bonus,
	})

func _show_results(gano: bool) -> void:
	_limpiar_flujo()
	var results = load(RUTA_RESULTADOS).instantiate()
	_flujo.add_child(results)
	results.configurar({
		"gano": gano,
		"stage": stage_index,
		"time": GameState.time,
		"kills": GameState.kills,
		"level": GameState.level,
		"crypto": _crypto_run,
		"hay_siguiente": gano and stage_index + 1 < Stages.cantidad(),
	})
	results.siguiente_solicitado.connect(_ir_a_stage.bind(stage_index + 1))
	results.retry_solicitado.connect(_ir_a_stage.bind(stage_index))
	results.menu_solicitado.connect(_ir_a_stage.bind(-1))

## Recarga la escena con la stage pedida (-1 = menú). GameState conserva
## stage_solicitada entre cargas (autoload); así el world se reinicia limpio.
func _ir_a_stage(index: int) -> void:
	GameState.stage_solicitada = index
	AudioManager.play_sfx("click", 3)
	get_tree().reload_current_scene()

# --- Fondo por stage: TileMap + parallax sutil (S9) -----------------------------

## Parallax de dos capas (colores de la paleta fija, movimiento reducido).
## Los rectángulos son lo bastante amplios para que sus bordes nunca queden
## a la vista (el ParallaxBackground sigue a la cámara, pero un rect
## finito delataría el borde al avanzar — bugfix cementerio S3).
func _build_parallax() -> void:
	var pb := ParallaxBackground.new()
	pb.name = "FondoParallax"
	var palette: Palette = GameState.PALETTE
	_capa_parallax(pb, Vector2(0.15, 0.15), palette.background)
	_capa_parallax(pb, Vector2(0.4, 0.4), palette.panel)
	add_child(pb)
	move_child(pb, 0) # detrás del TileMap

func _capa_parallax(pb: ParallaxBackground, escala: Vector2, color: Color) -> void:
	var capa := ParallaxLayer.new()
	capa.motion_scale = escala
	var rect := ColorRect.new()
	rect.color = color
	# 100000 px: cubre el desplazamiento máximo de una stage (600 s x 92 px/s
	# ≈ 55200 px) con margen para ambas capas (motion_scale < 1).
	rect.size = Vector2(100000, 100000)
	rect.position = Vector2(-50000, -50000)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(rect)
	pb.add_child(capa)

## Fondo de la stage: TileMap relleno con el tileset de la StageData (los
## tilesets nuevos se generan con tools/gen_tilesets.py). Las celdas se
## pintan centradas en el origin y el node Fondo se re-centra sobre el
## player cada frame (_seguir_background), de modo que el world pintado es
## efectivamente infinito (bugfix cementerio S3: antes el área era finita y
## al salir de ella se jugaba sin background).
func _build_background(stage: StageData) -> void:
	var mapa := $Fondo as TileMap
	var path := stage.path_tileset if stage.path_tileset != "" else "res://assets/tilesets/placa_base.png"
	var ts := TileSet.new()
	ts.tile_size = Vector2i(32, 32)
	var fuente := TileSetAtlasSource.new()
	fuente.texture = load(path)
	fuente.texture_region_size = Vector2i(32, 32)
	fuente.create_tile(Vector2i.ZERO)
	ts.add_source(fuente, 0)
	mapa.tile_set = ts
	# Misma área pintada que antes (100x75 celdas), centrada en el origin.
	for y in range(-38, 37):
		for x in range(-50, 50):
			mapa.set_cell(0, Vector2i(x, y), 0, Vector2i.ZERO)
	_seguir_background() # sin frame sin background al (re)iniciar la stage

## El background sigue al player: re-centra el TileMap en su posición cuantizada
## a la rejilla de tiles (múltiplos de tile_size) para que el área pintada
## rodee siempre al player (world efectivamente infinito). Se llama cada
## frame desde _process y al build el background.
func _seguir_background() -> void:
	var mapa := get_node_or_null("Fondo") as TileMap
	if mapa == null or mapa.tile_set == null or _player == null:
		return
	var tsz := mapa.tile_set.tile_size
	if tsz.x <= 0 or tsz.y <= 0:
		return
	var pos := _player.global_position
	var cuantizada := Vector2(
			roundf(pos.x / float(tsz.x)) * float(tsz.x),
			roundf(pos.y / float(tsz.y)) * float(tsz.y))
	if mapa.position != cuantizada:
		mapa.position = cuantizada

## Phase 4 T16: Control Panel opened from the menu; returns to the menu.
func _show_shop() -> void:
	_limpiar_flujo()
	var shop = load("res://scenes/ui/shop_panel.tscn").instantiate()
	_flujo.add_child(shop)
	shop.cerrado.connect(_show_menu)


## Phase 4 T17: character selection before stage selection.
func _show_character_select() -> void:
	_limpiar_flujo()
	var sel = load("res://scenes/ui/character_select.tscn").instantiate()
	_flujo.add_child(sel)
	sel.elegido.connect(func(_id: String) -> void: _show_seleccion())
	sel.volver_solicitado.connect(_show_menu)


## Phase 4 T18: achievements screen from the menu; returns to the menu.
func _show_achievements() -> void:
	_limpiar_flujo()
	var panel = load("res://scenes/ui/achievements_panel.tscn").instantiate()
	_flujo.add_child(panel)
	panel.cerrado.connect(_show_menu)
