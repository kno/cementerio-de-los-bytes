class_name EventBase
extends Node
## Common API of the scripted events (T8, S3). Each campaign event
## is its own script (Blue screen `pantallazo_azul`, Popup rain
## `lluvia_popups`, Overload `sobrecarga`) that
## inherits this class and exposes the same contract:
##   iniciar(duracion)   -> activates the event during `duracion` seconds
##   active (getter)     -> true while the event is running
##   finalizado(clave)   -> signal emitted once when it ends
##   duracion            -> default duration of the event (set by the subclass)
##   modificador_spawn   -> multiplier of the spawner interval while
##                          active (1.0 = no change)
##
## Subclasses override _al_iniciar/_al_procesar/_al_finalizar for
## their effects. Visual effects must respect the existing
## "efectos_visual" setting (SaveManager); mechanical ones always apply.
## It is triggered by the spawner according to the active stage's event
## table (scripts/systems/spawner.gd), which also emits the notice (banner + sfx).

signal finalizado(clave: String)

## Table key (and tr(): the notice uses EVENTO_<KEY>).
var clave := ""
## Duración por defecto del event (cada subclass la fija en _init).
var duracion := 0.0
## Multiplicador del intervalo de spawn del spawner mientras esté active.
var modificador_spawn := 1.0

var _restante := 0.0
var _active := false

## true mientras el event está en curso.
var active: bool:
	get:
		return _active

## Activa el event durante `duracion_segundos` segundos (no-op si ya active).
func iniciar(duracion_segundos: float) -> void:
	if _active or duracion_segundos <= 0.0:
		return
	_restante = duracion_segundos
	_active = true
	_al_iniciar()

## Cancela un event active sin emitir finalizado (cambio de stage).
func cancelar() -> void:
	if not _active:
		return
	_active = false
	_al_finalizar()

func _process(delta: float) -> void:
	if not _active:
		return
	if not GameState.jugando():
		_terminar() # la run terminó: el event no se prolonga a results
		return
	_restante -= delta
	if _restante > 0.0:
		_al_procesar(delta)
	else:
		_terminar()

func _terminar() -> void:
	_active = false
	_al_finalizar()
	finalizado.emit(clave)

# --- Hooks para subclasses ----------------------------------------------------

## Al activarse (efectos inmediatos: congelar, primera oleada...).
func _al_iniciar() -> void:
	pass

## Cada frame mientras el event está active.
func _al_procesar(_delta: float) -> void:
	pass

## Al terminar (cleanup reversible: restaurar modificadores, remove overlay...).
func _al_finalizar() -> void:
	pass