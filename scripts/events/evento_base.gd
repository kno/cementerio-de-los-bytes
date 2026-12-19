class_name EventoBase
extends Node
## API común de los eventos guionizados (T8, S3). Cada evento de la campaña
## es un script propio (Pantallazo azul, Lluvia de popups, Sobrecarga) que
## hereda de esta clase y expone el mismo contrato:
##   iniciar(duracion)   -> activa el evento durante `duracion` segundos
##   activo (getter)     -> true mientras el evento está en curso
##   finalizado(clave)   -> señal emitida una sola vez al terminar
##   duracion            -> duración por defecto del evento (la fija la subclass)
##   modificador_spawn   -> multiplicador del intervalo del spawner mientras
##                          está activo (1.0 = sin cambio)
##
## Las subclasses sobreescriben _al_iniciar/_al_procesar/_al_finalizar para
## sus efectos. Los efectos visuales deben respetar el ajuste existente
## "efectos_visual" (SaveManager); los mecánicos se mantienen siempre.
## Lo dispara el spawner según la tabla de eventos de la etapa activa
## (scripts/systems/spawner.gd), que además emite el aviso (banner + sfx).

signal finalizado(clave: String)

## Clave de la tabla (y de tr(): el aviso usa EVENTO_<CLAVE>).
var clave := ""
## Duración por defecto del evento (cada subclass la fija en _init).
var duracion := 0.0
## Multiplicador del intervalo de spawn del spawner mientras esté activo.
var modificador_spawn := 1.0

var _restante := 0.0
var _activo := false

## true mientras el evento está en curso.
var activo: bool:
	get:
		return _activo

## Activa el evento durante `duracion_segundos` segundos (no-op si ya activo).
func iniciar(duracion_segundos: float) -> void:
	if _activo or duracion_segundos <= 0.0:
		return
	_restante = duracion_segundos
	_activo = true
	_al_iniciar()

## Cancela un evento activo sin emitir finalizado (cambio de etapa).
func cancelar() -> void:
	if not _activo:
		return
	_activo = false
	_al_finalizar()

func _process(delta: float) -> void:
	if not _activo:
		return
	if not GameState.jugando():
		_terminar() # la partida terminó: el evento no se prolonga a resultados
		return
	_restante -= delta
	if _restante > 0.0:
		_al_procesar(delta)
	else:
		_terminar()

func _terminar() -> void:
	_activo = false
	_al_finalizar()
	finalizado.emit(clave)

# --- Hooks para subclasses ----------------------------------------------------

## Al activarse (efectos inmediatos: congelar, primera oleada...).
func _al_iniciar() -> void:
	pass

## Cada frame mientras el evento está activo.
func _al_procesar(_delta: float) -> void:
	pass

## Al terminar (limpieza reversible: restaurar modificadores, quitar overlay...).
func _al_finalizar() -> void:
	pass