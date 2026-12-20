class_name EventoBase
extends Node
## API común de los events guionizados (T8, S3). Cada event de la campaña
## es un script propio (Pantallazo azul, Lluvia de popups, Sobrecarga) que
## hereda de esta clase y expone el mismo contrato:
##   iniciar(duracion)   -> activa el event durante `duracion` segundos
##   active (getter)     -> true mientras el event está en curso
##   finalizado(clave)   -> señal emitida una sola vez al terminar
##   duracion            -> duración por defecto del event (la fija la subclass)
##   modificador_spawn   -> multiplicador del intervalo del spawner mientras
##                          está active (1.0 = sin cambio)
##
## Las subclasses sobreescriben _al_iniciar/_al_procesar/_al_finalizar para
## sus efectos. Los efectos visuales deben respetar el ajuste existente
## "efectos_visual" (SaveManager); los mecánicos se manhasn siempre.
## Lo dispara el spawner según la tabla de events de la stage activa
## (scripts/systems/spawner.gd), que además emite el notice (banner + sfx).

signal finalizado(clave: String)

## Clave de la tabla (y de tr(): el notice usa EVENTO_<CLAVE>).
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