extends CanvasLayer
## Selección de etapa (T7, S8): tarjetas de las 5 etapas con desbloqueo
## progresivo (SaveManager: etapa_desbloqueada) y mejor resultado por etapa.
## Sólo emite señales: la navegación la cablea main.gd.

signal etapa_elegida(indice: int)
signal volver_solicitado

var _tarjetas: VBoxContainer
var _aviso: Label
var _aviso_t := 0.0

func _ready() -> void:
	layer = 10
	_tarjetas = %Tarjetas
	_aviso = %Aviso
	_aviso.visible = false
	# Godot no auto-traduce el text de las escenas: las claves se resuelven
	# aquí en runtime (bugfix cementerio-bugfix-playtest2 S1).
	%Titulo.text = tr("SELECCION_TITULO")
	%BotonVolver.text = tr("BTN_VOLVER")
	UIManager.apply_safe_area($Margen)
	%BotonVolver.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 3)
		volver_solicitado.emit())
	refrescar()

## (Re)construye las tarjetas desde el catálogo + SaveManager.
func refrescar() -> void:
	for h in _tarjetas.get_children():
		_tarjetas.remove_child(h)
		h.queue_free()
	for i in Etapas.cantidad():
		var stage := Etapas.obtener(i)
		var boton := Button.new()
		boton.custom_minimum_size = Vector2(0, 40)
		boton.text = _texto_tarjeta(i, stage)
		var desbloqueada: bool = SaveManager.etapa_desbloqueada(i)
		boton.disabled = not desbloqueada
		var indice := i
		boton.pressed.connect(func() -> void:
			if not desbloqueada:
				AudioManager.play_sfx("error", 3)
				_aviso.text = tr("SELECCION_BLOQUEADA")
				_aviso.visible = true
				_aviso_t = 1.4
				return
			AudioManager.play_sfx("confirm", 3)
			etapa_elegida.emit(indice))
		_tarjetas.add_child(boton)

func _texto_tarjeta(indice: int, stage: StageData) -> String:
	if stage == null:
		return "Etapa %d" % (indice + 1)
	var lineas := tr(str(stage.nombre_clave))
	if not SaveManager.etapa_desbloqueada(indice):
		return lineas + "\n" + tr("SELECCION_BLOQUEADA")
	var mejor: Array = SaveManager.obtener_mejor_resultado(indice)
	if not mejor.is_empty():
		lineas += "\n" + tr("SELECCION_MEJOR") % [int(mejor[0]), _formato_tiempo(float(mejor[1]))]
	return lineas

func _formato_tiempo(segundos: float) -> String:
	var s := int(segundos)
	return "%d:%02d" % [int(s / 60.0), s % 60]

func _process(delta: float) -> void:
	if _aviso_t > 0.0:
		_aviso_t -= delta
		if _aviso_t <= 0.0:
			_aviso.visible = false