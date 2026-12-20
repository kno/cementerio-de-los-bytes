extends CanvasLayer
## Menú principal — UI Kit v2 "SENTINEL.EXE" (T2, S4, mock página 1):
## cabecera "SECTOR-7 · EN LÍNEA · V1.0" y "(C) 1994 BYTEWORKS · ANTIVIRUS",
## ventana de consola con efecto de escritura (MEM CHK / MONTAR / PROCESOS
## PARÁSITOS / INFECCIÓN CRÍTICA), botones JUGAR (primario), OPCIONES y
## SALIR (deshabilitado en web con motivo visible) y línea RÉCORD / BAJAS /
## N.MÁX desde SaveManager. Sólo emite señales: la navegación la cablea
## main.gd (flujo de campaña), así las pantallas son instanciables y
## navegables por señal en las pruebas headless.

signal jugar_solicitado
signal opciones_solicitado
signal salir_solicitado

## Efecto de escritura de la consola (caracteres por segundo).
const CPS_CONSOLA := 40.0
## Pausa inicial antes de empezar a escribir (la consola "arranca").
const RETARSO_CONSOLA := 0.35

var _aviso: Label
var _aviso_t := 0.0
var _consola: Label
var _consola_texto := ""
var _consola_idx := 0
var _consola_t := 0.0
var _consola_lista := false

func _ready() -> void:
	layer = 10
	_aviso = %Aviso
	_aviso.visible = false
	# Godot no auto-traduce el text de las escenas: las claves se resuelven
	# aquí en runtime (bugfix cementerio-bugfix-playtest2 S1).
	%Cabecera.text = tr("TITLE_HEADER")
	%Titulo.text = tr("GAME_TITLE")
	%Copyright.text = tr("TITLE_COPYRIGHT")
	%BotonJugar.text = tr("MENU_PLAY")
	%BotonOpciones.text = tr("MENU_OPTIONS")
	%BotonSalir.text = tr("MENU_QUIT")
	# Ventana de consola: las 4 líneas de arranque se escriben solas (S4).
	_consola = %ConsolaTexto
	_consola.text = ""
	_consola_texto = "\n".join([
			tr("TITLE_CONSOLA_MEM"), tr("TITLE_CONSOLA_MONTAR"),
			tr("TITLE_CONSOLA_PROCESOS"), tr("TITLE_CONSOLA_INFECCION")])
	# SALIR en web: el navegador no permite cerrar la pestaña, así que el
	# botón queda deshabilitado con el motivo visible (mock: "< SALIR (WEB)").
	if Platform.is_web():
		%BotonSalir.disabled = true
		%MotivoSalir.text = tr("MENU_SALIR_WEB")
		%MotivoSalir.visible = true
	_refrescar_record()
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

## Completa la consola al instante (salta el efecto de escritura; lo usan
## las pruebas headless y sirve de gancho para omitir el efecto por toque).
func completar_consola() -> void:
	_consola_idx = _consola_texto.length()
	_consola_lista = true
	_consola.text = _consola_texto

## Línea RÉCORD / BAJAS / N.MÁX: mejores resultados por etapa (SaveManager):
## mejor tiempo registrado, máximas bajas y nivel máximo alcanzado.
func _refrescar_record() -> void:
	var mejor_tiempo := -1.0
	var max_bajas := 0
	var max_nivel := 0
	for i in SaveManager.ETAPAS:
		var r: Array = SaveManager.obtener_mejor_resultado(i)
		if r.is_empty():
			continue
		# Entrada: [bajas, tiempo_seg, nivel, victoria, cripto].
		max_bajas = maxi(max_bajas, int(r[0]))
		max_nivel = maxi(max_nivel, int(r[2]))
		var t := float(r[1])
		if t > 0.0 and (mejor_tiempo < 0.0 or t < mejor_tiempo):
			mejor_tiempo = t
	var tiempo_txt := "--:--"
	if mejor_tiempo >= 0.0:
		tiempo_txt = "%02d:%02d" % [int(mejor_tiempo / 60.0), int(mejor_tiempo) % 60]
	%Record.text = "%s %s · %s %04d · %s N.%d" % [tr("MENU_RECORD"), tiempo_txt, \
			tr("RECORD_BAJAS"), max_bajas, tr("MENU_NMAX"), max_nivel]

func _process(delta: float) -> void:
	# Efecto de escritura: caracteres progresivos de la consola de arranque.
	if not _consola_lista and _consola_idx < _consola_texto.length():
		_consola_t += delta
		if _consola_t >= RETARSO_CONSOLA:
			var objetivo := int((_consola_t - RETARSO_CONSOLA) * CPS_CONSOLA)
			objetivo = mini(objetivo, _consola_texto.length())
			if objetivo > _consola_idx:
				_consola_idx = objetivo
				_consola.text = _consola_texto.left(_consola_idx)
				if _consola_idx >= _consola_texto.length():
					_consola_lista = true
	if _aviso_t > 0.0:
		_aviso_t -= delta
		if _aviso_t <= 0.0:
			_aviso.visible = false