extends CanvasLayer
## Menú principal (T7, S8): jugar, opciones (placeholder hasta la fase 6) y
## salir. Sólo emite señales: la navegación la cablea main.gd (flujo de
## campaña), así las pantallas son instanciables y navegables por señal en
## las pruebas headless.

signal jugar_solicitado
signal opciones_solicitado
signal salir_solicitado

var _aviso: Label
var _aviso_t := 0.0

func _ready() -> void:
	layer = 10
	_aviso = %Aviso
	_aviso.visible = false
	# Godot no auto-traduce el text de las escenas: las claves se resuelven
	# aquí en runtime (bugfix cementerio-bugfix-playtest2 S1).
	%Titulo.text = tr("GAME_TITLE")
	%BotonJugar.text = tr("MENU_PLAY")
	%BotonOpciones.text = tr("MENU_OPTIONS")
	%BotonSalir.text = tr("MENU_QUIT")
	UIManager.apply_safe_area($Margen)
	%BotonJugar.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 3)
		jugar_solicitado.emit())
	%BotonOpciones.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 3)
		opciones_solicitado.emit()
		# Placeholder: las opciones completas son fase 6.
		_aviso.text = tr("MENU_OPCIONES_PROXIMO")
		_aviso.visible = true
		_aviso_t = 1.8)
	%BotonSalir.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 3)
		salir_solicitado.emit())

func _process(delta: float) -> void:
	if _aviso_t > 0.0:
		_aviso_t -= delta
		if _aviso_t <= 0.0:
			_aviso.visible = false