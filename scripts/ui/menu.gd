extends CanvasLayer
## Menú principal — UI Kit v2 "SENTINEL.EXE" (T2, S4, mock página 1):
## cabecera "SECTOR-7 · EN LÍNEA · V1.0" y "(C) 1994 BYTEWORKS · ANTIVIRUS",
## console window with a writing effect (MEM CHK / MOUNT / PROCESSES
## PARÁSITOS / INFECTIÓN CRÍTICA), buttons JUGAR (primario), OPCIONES y
## QUIT (disabled on web with a visible reason) and RECORD / KILLS /
## N.MAX lines from SaveManager. It only emits signals: navigation is
## wired by main.gd (campaign flow), so the screens are instanciable and
## navigable by signal in the headless tests.

signal jugar_solicitado
signal shop_solicitado
signal logros_solicitado
signal options_solicitado
signal salir_solicitado

## Console writing effect (characters per second).
const CPS_CONSOLA := 40.0
## Initial pause before starting to write (the console "boots").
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
	# Godot does not auto-translate scene text: keys are resolved
	# here at runtime (cemetery bugfix-playtest2 S1).
	%Header.text = tr("TITLE_HEADER")
	%Title.text = tr("GAME_TITLE")
	%Copyright.text = tr("TITLE_COPYRIGHT")
	%PlayButton.text = tr("MENU_PLAY")
	%OptionsButton.text = tr("MENU_OPTIONS")
	%QuitButton.text = tr("MENU_QUIT")
	# Console window: the 4 boot lines type themselves (S4).
	_consola = %ConsoleText
	_consola.text = ""
	var _l := [tr("TITLE_CONSOLA_MEM"), tr("TITLE_CONSOLA_MONTAR"),
			tr("TITLE_CONSOLA_PROCESOS"), tr("TITLE_CONSOLA_INFECTION")]
	_consola_text = "\n".join([_l[0] + " · " + _l[1], _l[2] + " · " + _l[3]])
	# QUIT on web: the browser does not allow closing the tab, so the
	# button stays disabled with a visible reason (mock: "< QUIT (WEB)").
	if Platform.is_web():
		%QuitButton.disabled = true
		%QuitReason.text = tr("MENU_SALIR_WEB")
		%QuitReason.visible = true
	# S1: long labels autowrap with min width 0: on narrow canvases
	# (e.g. 390x844 with integer scale) the menu does not overflow.
	for nn in [%Header, %Title, %Copyright, %Console, %Record]:
		var lb := nn as Label
		if lb != null:
			lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lb.custom_minimum_size = Vector2(0, lb.custom_minimum_size.y)
	# Título responsivo: en canvas estrechos (móvil con escala entera) la
	# palabra más larga del título desbordaba; el tamaño se ajusta al ancho.
	var vw := get_viewport().get_visible_rect().size.x
	var fs := 14
	if vw < 200.0:
		fs = 9
	elif vw < 240.0:
		fs = 11
	%Title.add_theme_font_size_override("font_size", fs)
	# S2 (advisor R3): the reservation is measured with the final joined
	# text and autowrap applied: the writing effect does not move buttons.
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
		# Placeholder: the full options are phase 6.
		_notice.text = tr("MENU_OPCIONES_PROXIMO")
		_notice.visible = true
		_notice_t = 1.8)
	%QuitButton.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 3)
		salir_solicitado.emit())

## Completes the console instantly (skips the writing effect; used by
## the headless tests and serves as a hook to skip the effect on touch).
func completar_consola() -> void:
	_consola_idx = _consola_text.length()
	_consola_lista = true
	_consola.text = _consola_text

## RECORD / KILLS / N.MAX line: best results per stage (SaveManager):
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
	# Writing effect: progressive characters of the boot console.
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