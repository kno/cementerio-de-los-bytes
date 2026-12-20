extends CanvasLayer
## Results screen (T7, S8): victory/defeat with the stats of the
## run (time, kills, level, crypto-bits ganados, stage) y buttons
## next stage / retry / menu. It only emits signals: main.gd wires
## them (scene reload with the requested stage).

signal siguiente_solicitado
signal retry_solicitado
signal menu_solicitado

var _titulo: Label
var _label_stage: Label
var _label_time: Label
var _label_kills: Label
var _label_level: Label
var _label_crypto: Label
var _button_siguiente: Button

func _ready() -> void:
	layer = 10
	_titulo = %Title
	_label_stage = %EtiquetaEtapa
	_label_time = %TimeLabel
	_label_kills = %KillsLabel
	_label_level = %EtiquetaNivel
	_label_crypto = %EtiquetaCripto
	_button_siguiente = %BotonSiguiente
	# Godot does not auto-translate scene text: keys are resolved
	# here at runtime (cemetery bugfix-playtest2 S1).
	%BotonSiguiente.text = tr("BTN_NEXT")
	%BotonReintentar.text = tr("BTN_RETRY")
	%BotonMenu.text = tr("BTN_MENU")
	UIManager.apply_safe_area($Margen)
	_button_siguiente.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 3)
		siguiente_solicitado.emit())
	%BotonReintentar.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 3)
		retry_solicitado.emit())
	%BotonMenu.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 3)
		menu_solicitado.emit())

## Fills the screen with the data of the finished run:
## {gano, stage, time, kills, level, crypto, hay_siguiente}.
func configurar(data: Dictionary) -> void:
	var gano := bool(data.get("gano", false))
	var palette: Palette = GameState.PALETTE
	_titulo.text = tr("RESULT_WIN") if gano else tr("GAME_OVER")
	_titulo.add_theme_color_override("font_color", palette.verde if gano else palette.rojo)
	var stage := Stages.fetch(int(data.get("stage", 0)))
	_label_stage.text = "%s: %s" % [tr("RESULT_ETAPA"), tr(str(stage.name_clave)) if stage != null else "-"]
	var segundos := int(float(data.get("time", 0.0)))
	_label_time.text = "%s: %d:%02d" % [tr("RESULT_TIME"), int(segundos / 60.0), segundos % 60]
	_label_kills.text = "%s: %d" % [tr("HUD_KILLS"), int(data.get("kills", 0))]
	_label_level.text = "%s: %d" % [tr("HUD_LEVEL"), int(data.get("level", 1))]
	_label_crypto.text = "%s: +%d" % [tr("RESULT_CRIPTO"), int(data.get("crypto", 0))]
	# Without a next stage (defeat or last stage): the button stays unactionable.
	_button_siguiente.visible = bool(data.get("hay_siguiente", false))