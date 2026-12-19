extends Node2D
## Escena principal (T7, S8): recibe la etapa y gestiona el flujo completo de
## campaña: menú → selección de etapa → partida → victoria/derrota con
## resultados. El fondo TileMap y el parallax los construye la StageData de la
## etapa activa; el spawner lee su tabla de oleadas (scripts/systems/spawner.gd).
##
## Ganchos de prueba (tools/check_project.gd): `semilla_partida` fija y
## `omitir_menu` (iniciar la partida directamente sin pasar por los menús).

const RUTA_MENU := "res://scenes/ui/menu.tscn"
const RUTA_SELECCION := "res://scenes/ui/seleccion_etapa.tscn"
const RUTA_RESULTADOS := "res://scenes/ui/resultados.tscn"
## Cripto-bits de bonus por victoria (los de élites/ransomware los suma el
## spawner durante la partida; la tienda es fase 4).
const CRIPTO_VICTORIA := 25
const CRIPTO_VICTORIA_JEFE := 100

var grid: SpatialGrid
## Semilla forzada de la partida (pruebas deterministas, ver
## tools/check_project.gd); -1 = semilla aleatoria por partida (juego real).
var semilla_partida := -1
## Índice de etapa de esta partida (lo usa omitir_menu y las pruebas).
var etapa_indice := 0
## true = iniciar la partida directamente, sin menú (gancho de pruebas).
var omitir_menu := false

var _pool_enemigos: PoolsEnemigos
var _proyectiles: PoolNodos
var _ondas: PoolNodos
var _chispas: PoolNodos
var _spawner: Node
var _jugador: CharacterBody2D
var _gemas: Node2D
var _objetos: Node2D
var _hud: CanvasLayer
var _flujo: CanvasLayer
var _stage: StageData
var _cripto_partida := 0
var _resultados_mostrados := false

func _ready() -> void:
	_construir_parallax()
	grid = $Grid
	_pool_enemigos = $"Enemigos/Pool"
	_proyectiles = $Proyectiles
	_ondas = $Ondas
	_chispas = $Chispas
	_spawner = $Spawner
	_jugador = $Jugador
	_gemas = $Gemas
	_objetos = $Objetos
	_hud = $HUD
	_flujo = $Flujo
	# Cableado entre sistemas (todo ya está pre-instanciado por los pools).
	_jugador.configurar(grid, _proyectiles, _ondas, _chispas)
	_spawner.configurar(_pool_enemigos, grid, _jugador)
	_gemas.configurar(_jugador)
	_objetos.configurar(_jugador, grid)
	_jugador.jugador_muerto.connect(_finalizar.bind(false))
	_spawner.miniboss_spawn.connect(_on_miniboss_spawn)
	_spawner.jefe_spawn.connect(_on_jefe_spawn)
	_spawner.cripto_ganado.connect(_on_cripto_ganado)
	_spawner.evento_aviso.connect(_on_evento_aviso)
	if omitir_menu or GameState.etapa_solicitada >= 0:
		# Arranque directo (pruebas con omitir_menu, o retry/siguiente etapa
		# después de recargar la escena).
		var indice := GameState.etapa_solicitada if GameState.etapa_solicitada >= 0 else etapa_indice
		elegir_etapa(indice)
	else:
		_mostrar_menu()

## Condición de victoria: el escaneo llega a 100 % (o el jefe muere, vía
## señal jefe_muerto del spawner).
func _process(_delta: float) -> void:
	_seguir_fondo()
	if GameState.jugando() and GameState.progreso_escaneo() >= 1.0:
		_finalizar(true)

# --- Flujo de menús (S8) -------------------------------------------------------

func _mostrar_menu() -> void:
	GameState.volver_al_menu()
	GameState.etapa_solicitada = -1
	_limpiar_flujo()
	AudioManager.play_menu_music(0.6)
	var menu = load(RUTA_MENU).instantiate()
	_flujo.add_child(menu)
	menu.jugar_solicitado.connect(_mostrar_seleccion)
	menu.salir_solicitado.connect(func() -> void: get_tree().quit())
	# Opciones: placeholder hasta la fase 6 (el menú muestra un aviso propio).

func _mostrar_seleccion() -> void:
	_limpiar_flujo()
	var seleccion = load(RUTA_SELECCION).instantiate()
	_flujo.add_child(seleccion)
	seleccion.etapa_elegida.connect(elegir_etapa)
	seleccion.volver_solicitado.connect(_mostrar_menu)

## Inicia la partida de la etapa `indice` (lo llama la selección, el arranque
## directo o los botones de resultados tras recargar).
func elegir_etapa(indice: int) -> void:
	_limpiar_flujo()
	etapa_indice = clampi(indice, 0, Etapas.cantidad() - 1)
	_stage = Etapas.obtener(etapa_indice)
	if _stage == null:
		push_error("main: etapa inválida %d" % indice)
		_mostrar_menu()
		return
	_construir_fondo(_stage)
	GameState.duracion_partida = _stage.duracion_segundos
	GameState.nueva_partida(semilla_partida)
	_spawner.establecer_etapa(_stage)
	_cripto_partida = 0
	_resultados_mostrados = false
	AudioManager.play_game_music(0.6)

func _limpiar_flujo() -> void:
	for h in _flujo.get_children():
		_flujo.remove_child(h)
		h.queue_free()

# --- Partida: jefe, miniboss y cripto-bits -------------------------------------

func _on_cripto_ganado(cantidad: int) -> void:
	_cripto_partida += cantidad

## Aviso de evento guionizado (T8, S3): banner accesible en el HUD + sfx y
## ducking de música (el efecto mecánico/visual lo aplica el propio evento).
func _on_evento_aviso(clave: String) -> void:
	if _hud != null:
		_hud.mostrar_aviso_evento(clave)
	AudioManager.play_sfx("evento_aviso", 5)
	AudioManager.duck(-8.0, 0.1, 0.5, 0.8)

func _on_miniboss_spawn(nodo: Node2D) -> void:
	if _hud != null:
		_hud.mostrar_boss(tr(str(nodo.nombre_clave)), nodo)
		if nodo.has_signal("muerta"):
			nodo.muerta.connect(_on_miniboss_muerta)

func _on_miniboss_muerta(_tipo: String, _pos: Vector2, _es_elite: bool) -> void:
	if _hud != null:
		_hud.ocultar_boss()

func _on_jefe_spawn(nodo: Node2D) -> void:
	if _hud != null:
		_hud.mostrar_boss(tr("JEFE_KERNEL_CORRUPTO"), nodo)
	nodo.jefe_muerto.connect(_on_jefe_muerto)

## El jefe muerto termina la etapa en victoria (sólo el núcleo lo tiene).
func _on_jefe_muerto(_posicion: Vector2) -> void:
	if _hud != null:
		_hud.ocultar_boss()
	_finalizar(true)

# --- Final de partida y resultados ----------------------------------------------

## Victoria (escaneo 100 % o jefe muerto) o derrota (jugador muerto): guarda
## el progreso y muestra la pantalla de resultados con estadísticas.
func _finalizar(gano: bool) -> void:
	if not GameState.jugando() or _resultados_mostrados:
		return
	_resultados_mostrados = true
	GameState.finalizar()
	AudioManager.stop_music(0.8)
	AudioManager.play_sfx("confirm" if gano else "dano", 5)
	UIManager.vibrate(140)
	_guardar_progreso(gano)
	_mostrar_resultados(gano)

func _guardar_progreso(gano: bool) -> void:
	var bonus := 0
	if gano:
		bonus = CRIPTO_VICTORIA_JEFE if (_stage != null and _stage.tiene_jefe()) else CRIPTO_VICTORIA
	SaveManager.sumar_cripto_bits(_cripto_partida + bonus)
	if gano and etapa_indice + 1 < Etapas.cantidad():
		SaveManager.desbloquear_etapa(etapa_indice + 1)
	SaveManager.registrar_resultado(etapa_indice, {
		"bajas": GameState.bajas,
		"tiempo_seg": GameState.tiempo,
		"nivel": GameState.nivel,
		"victoria": gano,
		"cripto": _cripto_partida + bonus,
	})

func _mostrar_resultados(gano: bool) -> void:
	_limpiar_flujo()
	var resultados = load(RUTA_RESULTADOS).instantiate()
	_flujo.add_child(resultados)
	resultados.configurar({
		"gano": gano,
		"etapa": etapa_indice,
		"tiempo": GameState.tiempo,
		"bajas": GameState.bajas,
		"nivel": GameState.nivel,
		"cripto": _cripto_partida,
		"hay_siguiente": gano and etapa_indice + 1 < Etapas.cantidad(),
	})
	resultados.siguiente_solicitado.connect(_ir_a_etapa.bind(etapa_indice + 1))
	resultados.reintentar_solicitado.connect(_ir_a_etapa.bind(etapa_indice))
	resultados.menu_solicitado.connect(_ir_a_etapa.bind(-1))

## Recarga la escena con la etapa pedida (-1 = menú). GameState conserva
## etapa_solicitada entre cargas (autoload); así el mundo se reinicia limpio.
func _ir_a_etapa(indice: int) -> void:
	GameState.etapa_solicitada = indice
	AudioManager.play_sfx("click", 3)
	get_tree().reload_current_scene()

# --- Fondo por etapa: TileMap + parallax sutil (S9) -----------------------------

## Parallax de dos capas (colores de la paleta fija, movimiento reducido).
## Los rectángulos son lo bastante amplios para que sus bordes nunca queden
## a la vista (el ParallaxBackground sigue a la cámara, pero un rect
## finito delataría el borde al avanzar — bugfix cementerio S3).
func _construir_parallax() -> void:
	var pb := ParallaxBackground.new()
	pb.name = "FondoParallax"
	var palette: Palette = GameState.PALETTE
	_capa_parallax(pb, Vector2(0.15, 0.15), palette.fondo)
	_capa_parallax(pb, Vector2(0.4, 0.4), palette.panel)
	add_child(pb)
	move_child(pb, 0) # detrás del TileMap

func _capa_parallax(pb: ParallaxBackground, escala: Vector2, color: Color) -> void:
	var capa := ParallaxLayer.new()
	capa.motion_scale = escala
	var rect := ColorRect.new()
	rect.color = color
	# 100000 px: cubre el desplazamiento máximo de una etapa (600 s x 92 px/s
	# ≈ 55200 px) con margen para ambas capas (motion_scale < 1).
	rect.size = Vector2(100000, 100000)
	rect.position = Vector2(-50000, -50000)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(rect)
	pb.add_child(capa)

## Fondo de la etapa: TileMap relleno con el tileset de la StageData (los
## tilesets nuevos se generan con tools/gen_tilesets.py). Las celdas se
## pintan centradas en el origen y el nodo Fondo se re-centra sobre el
## jugador cada frame (_seguir_fondo), de modo que el mundo pintado es
## efectivamente infinito (bugfix cementerio S3: antes el área era finita y
## al salir de ella se jugaba sin fondo).
func _construir_fondo(stage: StageData) -> void:
	var mapa := $Fondo as TileMap
	var ruta := stage.ruta_tileset if stage.ruta_tileset != "" else "res://assets/tilesets/placa_base.png"
	var ts := TileSet.new()
	ts.tile_size = Vector2i(32, 32)
	var fuente := TileSetAtlasSource.new()
	fuente.texture = load(ruta)
	fuente.texture_region_size = Vector2i(32, 32)
	fuente.create_tile(Vector2i.ZERO)
	ts.add_source(fuente, 0)
	mapa.tile_set = ts
	# Misma área pintada que antes (100x75 celdas), centrada en el origen.
	for y in range(-38, 37):
		for x in range(-50, 50):
			mapa.set_cell(0, Vector2i(x, y), 0, Vector2i.ZERO)
	_seguir_fondo() # sin frame sin fondo al (re)iniciar la etapa

## El fondo sigue al jugador: re-centra el TileMap en su posición cuantizada
## a la rejilla de tiles (múltiplos de tile_size) para que el área pintada
## rodee siempre al jugador (mundo efectivamente infinito). Se llama cada
## frame desde _process y al construir el fondo.
func _seguir_fondo() -> void:
	var mapa := get_node_or_null("Fondo") as TileMap
	if mapa == null or mapa.tile_set == null or _jugador == null:
		return
	var tsz := mapa.tile_set.tile_size
	if tsz.x <= 0 or tsz.y <= 0:
		return
	var pos := _jugador.global_position
	var cuantizada := Vector2(
			roundf(pos.x / float(tsz.x)) * float(tsz.x),
			roundf(pos.y / float(tsz.y)) * float(tsz.y))
	if mapa.position != cuantizada:
		mapa.position = cuantizada