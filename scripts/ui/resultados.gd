extends CanvasLayer
## Pantalla de resultados (T7, S8): victoria/derrota con estadísticas de la
## partida (tiempo, bajas, nivel, cripto-bits ganados, etapa) y botones
## siguiente etapa / reintentar / menú. Sólo emite señales: main.gd las
## cablea (recarga de escena con la etapa pedida).

signal siguiente_solicitado
signal reintentar_solicitado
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
	%BotonSiguiente.text = tr("BTN_SIGUIENTE")
	%BotonReintentar.text = tr("BTN_REINTENTAR")
	%BotonMenu.text = tr("BTN_MENU")
	UIManager.apply_safe_area($Margen)
	_boton_siguiente.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 3)
		siguiente_solicitado.emit())
	%BotonReintentar.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 3)
		reintentar_solicitado.emit())
	%BotonMenu.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 3)
		menu_solicitado.emit())

## Rellena la pantalla con los datos de la partida terminada:
## {gano, etapa, tiempo, bajas, nivel, cripto, hay_siguiente}.
func configurar(datos: Dictionary) -> void:
	var gano := bool(datos.get("gano", false))
	var palette: Palette = GameState.PALETTE
	_titulo.text = tr("RESULT_WIN") if gano else tr("GAME_OVER")
	_titulo.add_theme_color_override("font_color", palette.verde if gano else palette.rojo)
	var stage := Etapas.obtener(int(datos.get("etapa", 0)))
	_etiqueta_etapa.text = "%s: %s" % [tr("RESULT_ETAPA"), tr(str(stage.nombre_clave)) if stage != null else "-"]
	var segundos := int(float(datos.get("tiempo", 0.0)))
	_etiqueta_tiempo.text = "%s: %d:%02d" % [tr("RESULT_TIEMPO"), int(segundos / 60.0), segundos % 60]
	_etiqueta_bajas.text = "%s: %d" % [tr("HUD_KILLS"), int(datos.get("bajas", 0))]
	_etiqueta_nivel.text = "%s: %d" % [tr("HUD_LEVEL"), int(datos.get("nivel", 1))]
	_etiqueta_cripto.text = "%s: +%d" % [tr("RESULT_CRIPTO"), int(datos.get("cripto", 0))]
	# Sin etapa siguiente (derrota o última etapa): el botón no queda accionable.
	_boton_siguiente.visible = bool(datos.get("hay_siguiente", false))