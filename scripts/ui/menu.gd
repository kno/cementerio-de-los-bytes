extends CanvasLayer
## Menú principal — UI Kit v2 "SENTINEL.EXE" (T2, S4, mock página 1):
## cabecera "SECTOR-7 · EN LÍNEA · V1.0" y "(C) 1994 BYTEWORKS · ANTIVIRUS",
## ventana de consola con efecto de escritura (MEM CHK / MONTAR / PROCESOS
## PARÁSITOS / INFECTIÓN CRÍTICA), buttons JUGAR (primario), OPCIONES y
## SALIR (deshabilitado en web con motivo visible) y línea RÉCORD / KILLS /
## N.MÁX desde SaveManager. Sólo emite señales: la navegación la cablea
## main.gd (flujo de campaña), así las pantallas son instanciables y
## navegables por señal en las pruebas headless.

signal jugar_solicitado
signal shop_solicitado
signal logros_solicitado
signal options_solicitado
signal salir_solicitado

## Efecto de escritura de la consola (caracteres por segundo).
const CPS_CONSOLA := 40.0
## Pausa inicial antes de empezar a escribir (la consola "arranca").
const RETARSO_CONSOLA := 0.35

var _notice: Label
var _notice_t := 0.0
var _consola: Label
var _consola_text := ""
var _consola_idx := 0
var _consola_t := 0.0
var _consola_lista := false

func _ready() -> void:
	layer = 10
	_notice = %Notice
	_notice.visible = false
	# Godot no auto-traduce el text de las escenas: las claves se resuelven
	# aquí en runtime (bugfix cementerio-bugfix-playtest2 S1).
	%Header.text = tr("TITLE_HEADER")
	%Title.text = tr("GAME_TITLE")
	%Copyright.text = tr("TITLE_COPYRIGHT")
	%PlayButton.text = tr("MENU_PLAY")
	%OptionsButton.text = tr("MENU_OPTIONS")
	%QuitButton.text = tr("MENU_QUIT")
	# Ventana de consola: las 4 líneas de arranque se escriben solas (S4).
	_consola = %ConsoleText
	_consola.text = ""
	var _l := [tr("TITLE_CONSOLA_MEM"), tr("TITLE_CONSOLA_MONTAR"),
			tr("TITLE_CONSOLA_PROCESOS"), tr("TITLE_CONSOLA_INFECTION")]
	_consola_text = "\n".join([_l[0] + " · " + _l[1], _l[2] + " · " + _l[3]])
	# SALIR en web: el navegador no permite close la pestaña, así que el
	# botón queda deshabilitado con el motivo visible (mock: "< SALIR (WEB)").
	if Platform.is_web():
		%QuitButton.disabled = true
		%QuitReason.text = tr("MENU_SALIR_WEB")
		%QuitReason.visible = true
	# S1: los labels largos hacen autowrap y ancho mínimo 0: en canvas
	# estrechos (p. ej. 390x844 con escala entera) el menú no desborda.
	for nn in [%Header, %Title, %Copyright, %Console, %Record]:
		var lb := nn as Label
		if lb != null:
			lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lb.custom_minimum_size = Vector2(0, lb.custom_minimum_size.y)
	# S2 (advisor R3): la reserva se mide con el texto final ya unido y
	# con el autowrap aplicado: el efecto de escritura no desplaza botones.
	_consola.text = _consola_text
	var h := _consola.get_combined_minimum_size().y
	_consola.text = ""
	_consola.custom_minimum_size = Vector2(0, h)
	_refrescar_record()
	UIManager.apply_safe_area($Margen)
	%AchButton.text = tr("BTN_ACH")
	%AchButton.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 3)
		logros_solicitado.emit())
	%ShopButton.text = tr("BTN_SHOP")
	%ShopButton.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 3)
		shop_solicitado.emit())
	%PlayButton.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 3)
		jugar_solicitado.emit())
	%OptionsButton.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 3)
		options_solicitado.emit()
		# Placeholder: las options completas son fase 6.
		_notice.text = tr("MENU_OPCIONES_PROXIMO")
		_notice.visible = true
		_notice_t = 1.8)
	%QuitButton.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 3)
		salir_solicitado.emit())

## Completa la consola al instante (salta el efecto de escritura; lo usan
## las pruebas headless y sirve de gancho para skip el efecto por toque).
func completar_consola() -> void:
	_consola_idx = _consola_text.length()
	_consola_lista = true
	_consola.text = _consola_text

## Línea RÉCORD / KILLS / N.MÁX: mejores results por stage (SaveManager):
## mejor time registrado, máximas kills y level máximo alcanzado.
func _refrescar_record() -> void:
	var best_time := -1.0
	var max_kills := 0
	var max_level := 0
	for i in SaveManager.ETAPAS:
		var r: Array = SaveManager.get_best_result(i)
		if r.is_empty():
			continue
		# Entrada: [kills, time_seg, level, victoria, crypto].
		max_kills = maxi(max_kills, int(r[0]))
		max_level = maxi(max_level, int(r[2]))
		var t := float(r[1])
		if t > 0.0 and (best_time < 0.0 or t < best_time):
			best_time = t
	var time_txt := "--:--"
	if best_time >= 0.0:
		time_txt = "%02d:%02d" % [int(best_time / 60.0), int(best_time) % 60]
	%Record.text = "%s %s · %s %04d · %s N.%d" % [tr("MENU_RECORD"), time_txt, \
			tr("RECORD_KILLS"), max_kills, tr("MENU_NMAX"), max_level]

func _process(delta: float) -> void:
	# Efecto de escritura: caracteres progresivos de la consola de arranque.
	if not _consola_lista and _consola_idx < _consola_text.length():
		_consola_t += delta
		if _consola_t >= RETARSO_CONSOLA:
			var objetivo := int((_consola_t - RETARSO_CONSOLA) * CPS_CONSOLA)
			objetivo = mini(objetivo, _consola_text.length())
			if objetivo > _consola_idx:
				_consola_idx = objetivo
				_consola.text = _consola_text.left(_consola_idx)
				if _consola_idx >= _consola_text.length():
					_consola_lista = true
	if _notice_t > 0.0:
		_notice_t -= delta
		if _notice_t <= 0.0:
			_notice.visible = false