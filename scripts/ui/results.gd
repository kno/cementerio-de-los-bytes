extends CanvasLayer
## Pantalla de results (T7, S8): victoria/derrota con estadísticas de la
## run (tiempo, kills, level, cripto-bits ganados, stage) y botones
## siguiente stage / retry / menú. Sólo emite señales: main.gd las
## cablea (recarga de escena con la stage pedida).

signal siguiente_solicitado
signal retry_solicitado
signal menu_solicitado

var _titulo: Label
var _etiqueta_etapa: Label
var _etiqueta_tiempo: Label
var _etiqueta_bajas: Label
var _etiqueta_nivel: Label
var _etiqueta_cripto: Label
var _boton_siguiente: Button

func _ready() -> void:
	layer = 10
	_titulo = %Titulo
	_etiqueta_etapa = %EtiquetaEtapa
	_etiqueta_tiempo = %EtiquetaTiempo
	_etiqueta_bajas = %EtiquetaBajas
	_etiqueta_nivel = %EtiquetaNivel
	_etiqueta_cripto = %EtiquetaCripto
	_boton_siguiente = %BotonSiguiente
	# Godot no auto-traduce el text de las escenas: las claves se resuelven
	# aquí en runtime (bugfix cementerio-bugfix-playtest2 S1).
	%BotonSiguiente.text = tr("BTN_NEXT")
	%BotonReintentar.text = tr("BTN_RETRY")
	%BotonMenu.text = tr("BTN_MENU")
	UIManager.apply_safe_area($Margen)
	_boton_siguiente.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 3)
		siguiente_solicitado.emit())
	%BotonReintentar.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 3)
		retry_solicitado.emit())
	%BotonMenu.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 3)
		menu_solicitado.emit())

## Rellena la pantalla con los datos de la run terminada:
## {gano, stage, tiempo, kills, level, cripto, hay_siguiente}.
func configurar(datos: Dictionary) -> void:
	var gano := bool(datos.get("gano", false))
	var palette: Palette = GameState.PALETTE
	_titulo.text = tr("RESULT_WIN") if gano else tr("GAME_OVER")
	_titulo.add_theme_color_override("font_color", palette.verde if gano else palette.rojo)
	var stage := Etapas.fetch(int(datos.get("stage", 0)))
	_etiqueta_etapa.text = "%s: %s" % [tr("RESULT_ETAPA"), tr(str(stage.nombre_clave)) if stage != null else "-"]
	var segundos := int(float(datos.get("tiempo", 0.0)))
	_etiqueta_tiempo.text = "%s: %d:%02d" % [tr("RESULT_TIME"), int(segundos / 60.0), segundos % 60]
	_etiqueta_bajas.text = "%s: %d" % [tr("HUD_KILLS"), int(datos.get("kills", 0))]
	_etiqueta_nivel.text = "%s: %d" % [tr("HUD_LEVEL"), int(datos.get("level", 1))]
	_etiqueta_cripto.text = "%s: +%d" % [tr("RESULT_CRIPTO"), int(datos.get("cripto", 0))]
	# Sin stage siguiente (derrota o última stage): el botón no queda accionable.
	_boton_siguiente.visible = bool(datos.get("hay_siguiente", false))