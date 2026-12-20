extends Node
## Global run state and signals shared between systems.

signal state_changed(nuevo: State)
signal level_up(level: int)
signal xp_changed(xp: int, necesaria: int)
signal kills_changed(kills: int)

enum State { MENU, JUGANDO, PAUSA, FIN }

const PALETTE: Palette = preload("res://resources/palette.tres")
## Default run duration (scan bar 0-100 %). The active stage
## (StageData.duracion_segundos) is set by main.gd at start.
const DURACION_PARTIDA := 15.0 * 60.0
## Infection level (T8, S5): 0-100. Rises with stage time
## (INFECTION_POR_SEG), scripted events (+8, added by the spawner)
## and elite deaths (+5, also the spawner). The chosen proportional
## penalty is on spawn rate: the spawner divides its interval by
## (1 + infection/200), up to +50 % spawns at infection 100 (see
## scripts/systems/spawner.gd). It drops with system-cleaning items
## (Backup -20, Defrag -10; see scripts/systems/items.gd). Reset at
## the start of each stage (new_run).
const INFECTION_POR_SEG := 0.05 # base rise per stage second (~27 at 540 s)

var state: State = State.MENU
var level := 1
var xp := 0
var kills := 0
var time := 0.0
## Duration of the current run (set by the stage's StageData).
var run_duration := DURACION_PARTIDA
## Stage requested for the next main.tscn load (-1 = show the menu);
## used by the menu flow and the results buttons (scene reload).
var stage_solicitada := -1
## Phase 2: seed of the deterministic upgrade roll (S7), accumulated
## retries (Retry/quarantine) and options quarantined for THIS run
## (excluded from future rolls). The level panel blocks the pause
## action while open.
var seed := 0
var reintentos := 0
var quarantine: Array[String] = []
var panel_level := false
## Infection level 0-100 (T8, S5; see the INFECTION_POR_SEG constant).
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
			return # the level panel manages its own pause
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
	infection = 0.0 # the meter resets at the start of each stage (S5)
	if forced_seed >= 0:
		seed = forced_seed # deterministic tests
	else:
		var r := RandomNumberGenerator.new()
		r.randomize()
		seed = r.randi()
	_seed_world()
	set_state(State.JUGANDO)

## Seeds the world RNGs (group "world") from the run seed.
## The real game uses a random seed per run; tools/check_project.gd uses
## a fixed seed so the simulation stays deterministic.
func _seed_world() -> void:
	get_tree().call_group("world", "reseed", seed)

## The level-up panel pauses the game while open.
func open_panel_level() -> void:
	panel_level = true
	set_state(State.PAUSA)

func close_panel_level() -> void:
	panel_level = false
	if state == State.PAUSA:
		set_state(State.JUGANDO)

## XP needed to go from the current level to the next one.
func xp_necesaria() -> int:
	return 5 + (level - 1) * 3

func gain_xp(cantidad: int) -> void:
	xp += cantidad
	while xp >= xp_necesaria():
		xp -= xp_necesaria()
		level += 1
		level_up.emit(level)
	xp_changed.emit(xp, xp_necesaria())

## Raises infection (events, elite deaths...) clamped to 0-100.
func add_infection(cantidad: float) -> void:
	infection = clampf(infection + cantidad, 0.0, 100.0)

## Lowers infection (system-cleaning items) with a floor at 0.
func reduce_infection(cantidad: float) -> void:
	infection = clampf(infection - cantidad, 0.0, 100.0)

func register_kill() -> void:
	kills += 1
	kills_changed.emit(kills)

## Scan progress, from 0.0 to 1.0 (against the active stage duration).
func progress_scan() -> float:
	return clampf(time / maxf(1.0, run_duration), 0.0, 1.0)

## Convenience helpers for other scripts (enums are not accessed cleanly
## through the autoload instance).
func jugando() -> bool:
	return state == State.JUGANDO

## The HUD must only be visible during the run: JUGANDO and PAUSA (with the
## level panel open the game is paused, but the HUD stays visible under the
## panel). In MENU and FIN it is hidden so its bars are not drawn over the
## menu texts (web start-screen bugfix).
func hud_debe_verse() -> bool:
	return state == State.JUGANDO or state == State.PAUSA

func ha_terminado() -> bool:
	return state == State.FIN

## Returns to the menu state (campaign flow, T7).
func volver_al_menu() -> void:
	set_state(State.MENU)

## Ends the run (FIN): used by victory (scan 100 %) and death.
func finalizar() -> void:
	set_state(State.FIN)

## Difficulty 0..1 along the stage; used by the spawner.
func dificultad() -> float:
	return clampf(time / maxf(1.0, run_duration), 0.0, 1.0)
