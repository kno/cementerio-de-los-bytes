extends Node
## Estado global de la run y señales shared entre sistemas.

signal state_changed(nuevo: State)
signal level_up(level: int)
signal xp_changed(xp: int, necesaria: int)
signal kills_changed(kills: int)

enum State { MENU, JUGANDO, PAUSA, FIN }

const PALETTE: Palette = preload("res://resources/palette.tres")
## Duración por defecto de una run (bar de scan 0-100 %). La stage
## activa (StageData.duracion_segundos) la fija main.gd al iniciar.
const DURACION_PARTIDA := 15.0 * 60.0
## Nivel de infección (T8, S5): 0-100. Sube con el time de stage
## (INFECTION_POR_SEG), los events guionizados (+8, lo suma el spawner)
## y la death de élites (+5, también el spawner). La penalización
## proporcional elegida es de ritmo de spawn: el spawner divide su intervalo
## por (1 + infección/200), hasta +50 % de spawns a infección 100 (ver
## scripts/systems/spawner.gd). Baja con los items que limpian el sistema
## (Backup -20, Defrag -10; ver scripts/systems/items.gd). Se resetea al
## empezar cada stage (new_run).
const INFECTION_POR_SEG := 0.05 # subida base por segundo de stage (~27 a los 540 s)

var state: State = State.MENU
var level := 1
var xp := 0
var kills := 0
var time := 0.0
## Duración de la run en curso (la fija la StageData de la stage).
var run_duration := DURACION_PARTIDA
## Etapa solicitada para la próxima carga de main.tscn (-1 = show el menú);
## la usan el flujo de menús y los buttons de results (recarga de escena).
var stage_solicitada := -1
## Fase 2: seed del roll determinista de mejoras (S7), reintentos
## acumulados (Reintentar/quarantine) y options en quarantine de ESTA
## run (se excluyen de rolls futuros). El panel de level bloquea la
## acción de pausa mientras está abierto.
var seed := 0
var reintentos := 0
var quarantine: Array[String] = []
var panel_level := false
## Nivel de infección 0-100 (T8, S5; ver la constante INFECTION_POR_SEG).
var infection := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(delta: float) -> void:
	if state == State.JUGANDO:
		time += delta
		infection = clampf(infection + INFECTION_POR_SEG * delta, 0.0, 100.0)

func set_state(nuevo: State) -> void:
	if nuevo == state:
		return
	state = nuevo
	get_tree().paused = (nuevo == State.PAUSA)
	state_changed.emit(nuevo)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if panel_level:
			return # el panel de level gestiona su propia pausa
		if state == State.JUGANDO:
			set_state(State.PAUSA)
		elif state == State.PAUSA:
			set_state(State.JUGANDO)

func new_run(forced_seed := -1) -> void:
	level = 1
	xp = 0
	kills = 0
	time = 0.0
	reintentos = 0
	quarantine.clear()
	panel_level = false
	infection = 0.0 # el medidor se resetea al empezar cada stage (S5)
	if forced_seed >= 0:
		seed = forced_seed # pruebas deterministas
	else:
		var r := RandomNumberGenerator.new()
		r.randomize()
		seed = r.randi()
	_seed_world()
	set_state(State.JUGANDO)

## Siembra los RNG del world (grupo "world") desde la seed de la run.
## El juego real usa seed aleatoria por run; tools/check_project.gd usa
## seed fija y así la simulación queda determinista.
func _seed_world() -> void:
	get_tree().call_group("world", "reseed", seed)

## El panel de subida de level pausa el juego mientras está abierto.
func open_panel_level() -> void:
	panel_level = true
	set_state(State.PAUSA)

func close_panel_level() -> void:
	panel_level = false
	if state == State.PAUSA:
		set_state(State.JUGANDO)

## XP necesaria para pasar del level actual al siguiente.
func xp_necesaria() -> int:
	return 5 + (level - 1) * 3

func gain_xp(cantidad: int) -> void:
	xp += cantidad
	while xp >= xp_necesaria():
		xp -= xp_necesaria()
		level += 1
		level_up.emit(level)
	xp_changed.emit(xp, xp_necesaria())

## Sube la infección (events, deaths de élite...) con tope 0-100.
func add_infection(cantidad: float) -> void:
	infection = clampf(infection + cantidad, 0.0, 100.0)

## Baja la infección (items que limpian el sistema) con suelo en 0.
func reduce_infection(cantidad: float) -> void:
	infection = clampf(infection - cantidad, 0.0, 100.0)

func register_kill() -> void:
	kills += 1
	kills_changed.emit(kills)

## Progreso del scan, de 0.0 a 1.0 (según la duración de la stage activa).
func progress_scan() -> float:
	return clampf(time / maxf(1.0, run_duration), 0.0, 1.0)

## Helpers de conveniencia para otros scripts (los enums no se acceden bien
## a través de la instancia del autoload).
func jugando() -> bool:
	return state == State.JUGANDO

## El HUD solo debe verse durante la run: JUGANDO y PAUSA (con el panel de
## level abierto el juego está pausado, pero el HUD sigue visible debajo del
## panel). En MENÚ y FIN se oculta para que sus bars no se dibujen encima de
## los texts de los menús (bugfix pantalla de inicio web).
func hud_debe_verse() -> bool:
	return state == State.JUGANDO or state == State.PAUSA

func ha_terminado() -> bool:
	return state == State.FIN

## Vuelve al estado de menú (flujo de campaña, T7).
func volver_al_menu() -> void:
	set_state(State.MENU)

## Termina la run (FIN): la usan la victoria (scan 100 %) y la death.
func finalizar() -> void:
	set_state(State.FIN)

## Dificultad 0..1 a lo largo de la stage; la usa el spawner.
func dificultad() -> float:
	return clampf(time / maxf(1.0, run_duration), 0.0, 1.0)
