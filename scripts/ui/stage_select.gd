extends CanvasLayer
## Selección de stage (T7, S8): cards de las 5 stages con desbloqueo
## progresivo (SaveManager: stage_unlocked) y mejor result por stage.
## Sólo emite señales: la navegación la cablea main.gd.

signal stage_chosen(index: int)
signal volver_solicitado

var _cards: VBoxContainer
var _notice: Label
var _notice_t := 0.0

func _ready() -> void:
	layer = 10
	_cards = %Tarjetas
	_notice = %Notice
	_notice.visible = false
	# Godot no auto-traduce el text de las escenas: las claves se resuelven
	# aquí en runtime (bugfix cementerio-bugfix-playtest2 S1).
	%Title.text = tr("STAGE_SELECT_TITLE")
	%BotonVolver.text = tr("BTN_BACK")
	UIManager.apply_safe_area($Margen)
	%BotonVolver.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 3)
		volver_solicitado.emit())
	refrescar()

## (Re)construye las cards desde el catálogo + SaveManager.
func refrescar() -> void:
	for h in _cards.get_children():
		_cards.remove_child(h)
		h.queue_free()
	for i in Etapas.cantidad():
		var stage := Etapas.fetch(i)
		var button := Button.new()
		button.custom_minimum_size = Vector2(0, 40)
		button.text = _text_card(i, stage)
		var desbloqueada: bool = SaveManager.stage_unlocked(i)
		button.disabled = not desbloqueada
		var index := i
		button.pressed.connect(func() -> void:
			if not desbloqueada:
				AudioManager.play_sfx("error", 3)
				_notice.text = tr("SELECCION_BLOQUEADA")
				_notice.visible = true
				_notice_t = 1.4
				return
			AudioManager.play_sfx("confirm", 3)
			stage_chosen.emit(index))
		_cards.add_child(button)

func _text_card(index: int, stage: StageData) -> String:
	if stage == null:
		return "Etapa %d" % (index + 1)
	var lineas := tr(str(stage.name_clave))
	if not SaveManager.stage_unlocked(index):
		return lineas + "\n" + tr("SELECCION_BLOQUEADA")
	var mejor: Array = SaveManager.get_best_result(index)
	if not mejor.is_empty():
		lineas += "\n" + tr("SELECCION_MEJOR") % [int(mejor[0]), _formato_time(float(mejor[1]))]
	return lineas

func _formato_time(segundos: float) -> String:
	var s := int(segundos)
	return "%d:%02d" % [int(s / 60.0), s % 60]

func _process(delta: float) -> void:
	if _notice_t > 0.0:
		_notice_t -= delta
		if _notice_t <= 0.0:
			_notice.visible = false