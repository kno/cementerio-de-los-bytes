extends CanvasLayer
## Menú principal — UI Kit v2 "SENTINEL.EXE" (T2, S4, mock página 1):
## cabecera "SECTOR-7 · EN LÍNEA · V1.0" y "(C) 1994 BYTEWORKS · ANTIVIRUS",
## título en dos líneas con dos colores y cursor parpadeante (mock): línea 1
## "CEMENTERIO" blanco TEXTO + línea 2 "DE LOS BYTES" cian SISTEMA con cursor,
## console window with a writing effect (MEM CHK / MOUNT / PROCESSES
## PARÁSITOS / INFECTIÓN CRÍTICA, left text + right status per row),
## buttons JUGAR (primario), OPCIONES y QUIT (disabled on web with the
## reason in its own line, %QuitReason) and the footer RÉCORD / KILLS /
## N.MÁX columns from SaveManager. It only emits signals: navigation is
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
## Left text per console row (the writing effect types these) and the
## right status per row (OK / SCAN REQUERIDO / empty), both built in _ready.
var _consola_left: Array = []
var _consola_status: Array = []
var _consola_text := ""
var _consola_idx := 0
var _consola_t := 0.0
var _consola_lista := false
## Cursor del título (mock): acumulador del parpadeo (0.5 s por estado) y
## estado del mismo. El parpadeo alterna la OPACIDAD de %Cursor, no su
## visibilidad: un HBoxContainer excluye de su layout a los hijos invisibles
## y el parpadeo desplazaría todo el menú (ui_layout_check exige que los
## botones no se muevan con la consola).
var _cursor_t := 0.0
var _cursor_encendido := true
## Cached Column minimum measured ONCE with the FINAL console text applied
## (_medir_min_consola). The fit-scale s is computed from this cache, so the
## scale/position are stable while the console types: the old every-frame
## recompute of get_combined_minimum_size() tracked the typed prefix (the
## min width grew 137 -> 175 px while typing) and made the whole menu
## wobble left/right (menu wobble bugfix).
var _min_cache := Vector2.ZERO

func _ready() -> void:
	layer = 10
	_notice = %Notice
	_notice.visible = false
	# Godot does not auto-translate scene text: keys are resolved
	# here at runtime (cemetery bugfix-playtest2 S1). Mock: the header
	# shows the text WITHOUT its version suffix; the version lives only at
	# the right (%VerLabel), not duplicated after the text.
	var header_txt := str(tr("TITLE_HEADER")).replace(" · V1.0", "")
	if header_txt.ends_with("·"):
		header_txt = header_txt.strip_edges()
	%Header.text = header_txt
	# Título en dos líneas con dos colores (mock S4), en mayúsculas: línea 1
	# (blanco TEXTO, %Title) = primera palabra; línea 2 (cian SISTEMA, %Title2)
	# = resto; el cursor %Cursor parpadea tras la línea 2 (_process). El corte
	# por la primera palabra es language-agnostic (es "Cementerio de los Bytes"
	# → "CEMENTERIO"/"DE LOS BYTES"; en "Graveyard of Bytes" → "GRAVEYARD"/"OF
	# BYTES").
	var titulo := str(tr("GAME_TITLE")).to_upper().strip_edges()
	var corte_titulo := titulo.find(" ")
	if corte_titulo >= 0:
		%Title.text = titulo.substr(0, corte_titulo)
		%Title2.text = titulo.substr(corte_titulo + 1).strip_edges()
	else:
		%Title.text = titulo
		%Title2.text = ""
	%Copyright.text = tr("TITLE_COPYRIGHT")
	%PlayButton.text = ("> " + tr("MENU_PLAY")).to_upper()
	%OptionsButton.text = tr("MENU_OPTIONS").to_upper()
	%AchButton.text = tr("BTN_ACH").to_upper()
	%ShopButton.text = tr("BTN_SHOP").to_upper()
	# Console window: the 4 boot lines type themselves (S4). Each value is
	# split language-agnostic into left text + right status: trailing
	# " OK" -> status OK; otherwise the part after the LAST "·" is the
	# status; without status the row carries its whole text on the left.
	var _l := [tr("TITLE_CONSOLA_MEM"), tr("TITLE_CONSOLA_MONTAR"),
			tr("TITLE_CONSOLA_PROCESOS"), tr("TITLE_CONSOLA_INFECTION")]
	_consola_left.clear()
	_consola_status.clear()
	for v in _l:
		var s := str(v)
		var left := s
		var status := ""
		if s.ends_with(" OK"):
			left = s.left(s.length() - 3)
			status = "OK"
		elif "·" in s:
			var corte := s.rfind("·")
			left = s.left(corte).strip_edges()
			status = s.substr(corte + 1).strip_edges()
		_consola_left.append(left)
		_consola_status.append(status)
	for i in 4:
		var txt: Label = get_node("%ConTxt" + str(i + 1))
		var sta: Label = get_node("%ConSta" + str(i + 1))
		txt.text = ""
		sta.text = _consola_status[i]
		sta.visible = false
	_consola_text = "\n".join(_consola_left)
	# The fit-scale cache is measured with the FINAL text (see _min_cache).
	# QUIT on web: the browser does not allow closing the tab, so the
	# button stays disabled and keeps its SHORT text (the long concatenated
	# "SALIR · SALIR NO DISPONIBLE EN WEB" clipped on narrow canvases,
	# 390x844 web); the reason moves to its own line, %QuitReason
	# (visible = true; autowrap WORD_SMART + font 7 in the scene). Non-web
	# keeps the plain short text, enabled.
	if Platform.is_web():
		%QuitButton.text = tr("MENU_QUIT").to_upper()
		%QuitButton.disabled = true
		%QuitReason.text = tr("MENU_SALIR_WEB")
		%QuitReason.visible = true
	else:
		%QuitButton.text = tr("MENU_QUIT").to_upper()
	# S1: long labels autowrap with min width 0: on narrow canvases
	# (e.g. 390x844 with integer scale) the menu does not overflow.
	for nn in [%Header, %Title, %Title2, %Copyright, %Console]:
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
	# Mock: la línea 2 lee más pequeña que la línea 1 (artboard 32px vs
	# 22px): fs responsivo menos 3, clampado a ≥ 7.
	var fs2 := maxi(7, fs - 3)
	%Title2.add_theme_font_size_override("font_size", fs2)
	# La línea 2 viaja en un HBox junto al cursor (el grupo queda centrado con
	# HBox.alignment): su ancho mínimo se mide con la fuente final para que el
	# cursor quede pegado al texto. Si el texto no cabe en el canvas, se limita
	# al ancho disponible y el autowrap WORD_SMART parte por palabras (S1: el
	# menú no desborda en canvas estrechos).
	var fuente2: Font = %Title2.get_theme_font("font")
	if fuente2 != null:
		var ancho2 := int(fuente2.get_string_size(str(%Title2.text), \
				HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs2).x)
		var ancho_disp := maxi(0, int(vw) - 48) # márgenes+scrollbar+cursor+separación
		%Title2.custom_minimum_size = Vector2(mini(ancho2, ancho_disp), \
				%Title2.custom_minimum_size.y)
	# S2 (advisor R3): the reservation is measured with the final joined
	# text and autowrap applied: the writing effect does not move buttons.
	_refrescar_record()
	UIManager.apply_safe_area($Margen)
	# Fit-scale (the menu has no ScrollContainer: no scrollbars can ever
	# appear): when the content does not fit the viewport it is scaled down
	# uniformly instead of scrolling. Re-run on every viewport resize, once
	# more a frame later (post-layout) and while the console types (its min
	# width grows with the typed text: 137 -> 175 px measured at 390x844).
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_redimension):
		vp.size_changed.connect(_on_viewport_redimension)
	# The cache cannot be measured inside _ready: the autowrap labels have no
	# laid-out width yet (size.x = 0 -> their wrapped minimum height blows up,
	# 1283 px observed), so it is (re)filled by _refrescar_min_cache() once the
	# Column has been laid out at the current width (first frame, viewport
	# resize, completar_consola).
	_min_cache = Vector2.ZERO
	_fit_menu()
	_refrescar_min_cache()
	call_deferred("_fit_menu")
	%AchButton.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 3)
		logros_solicitado.emit())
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

## Total characters of the 4 console lefts: _consola_idx is a GLOBAL
## character counter that spans all rows sequentially.
func _consola_total() -> int:
	var total := 0
	for l in _consola_left:
		total += str(l).length()
	return total

## Applies the writing state to the 4 rows: each row shows the prefix of
## its left up to the remaining global chars, and its right status becomes
## visible only once that row is fully typed.
func _aplicar_consola() -> void:
	var acumulado := 0
	for i in _consola_left.size():
		var left := str(_consola_left[i])
		var avail := clampi(_consola_idx - acumulado, 0, left.length())
		var txt: Label = get_node("%ConTxt" + str(i + 1))
		var sta: Label = get_node("%ConSta" + str(i + 1))
		txt.text = left.left(avail)
		sta.visible = avail >= left.length()
		acumulado += left.length()

## Completes the console instantly (skips the writing effect; used by
## the headless tests and serves as a hook to skip the effect on touch).
func completar_consola() -> void:
	_consola_idx = _consola_total()
	_consola_lista = true
	_aplicar_consola()
	# The cache already holds the full-text min; recompute anyway (cheap and
	# idempotent) so a stale cache can never survive, then refit.
	_refrescar_min_cache(true)
	_fit_menu()

## Measures the Column minimum ONCE with the FINAL console text applied:
## temporarily sets the 4 ConTxt labels to their full left texts and their
## status labels visible, reads get_combined_minimum_size() and restores
## the current (empty/typed) state. The fit-scale must not depend on the
## typed prefix (the menu wobble bugfix): with the cache the every-frame
## re-application of scale/position becomes idempotent and stable.
func _medir_min_consola() -> Vector2:
	var col := get_node_or_null("Margen/Column") as Control
	if col == null or _consola_left.is_empty():
		return Vector2.ZERO
	var guardados_texto: Array = []
	var guardados_vis: Array = []
	for i in _consola_left.size():
		var txt: Label = get_node_or_null("%ConTxt" + str(i + 1))
		if txt == null:
			continue
		var sta: Label = get_node_or_null("%ConSta" + str(i + 1))
		guardados_texto.append(txt.text)
		guardados_vis.append(sta.visible if sta != null else false)
		txt.text = str(_consola_left[i])
		if sta != null:
			sta.visible = true
	var m := col.get_combined_minimum_size()
	for i in guardados_texto.size():
		var txt: Label = get_node("%ConTxt" + str(i + 1))
		txt.text = guardados_texto[i]
		var sta: Label = get_node_or_null("%ConSta" + str(i + 1))
		if sta != null:
			sta.visible = guardados_vis[i]
	return m

## Refreshes the cached Column min (the min depends on the viewport width:
## autowrap widths and Title2's custom min are measured from the viewport).
## The measurement is only valid once the Column has been laid out at the
## CURRENT width (the autowrap labels wrap against their laid-out width; at
## size.x = 0 or a stale width their wrapped minimum height is garbage). So
## the refresh is rejected until the Column width equals the width the
## MarginContainer will give it at this viewport; `force` bypasses the guard
## (completar_consola runs post-layout).
func _refrescar_min_cache(force: bool = false) -> bool:
	var col := get_node_or_null("Margen/Column") as Control
	var margen := get_node_or_null("Margen") as Control
	if col == null or margen == null:
		return false
	if not force:
		var esperado := margen.size.x - \
				margen.get_theme_constant("margin_left") - \
				margen.get_theme_constant("margin_right")
		if absf(col.size.x - esperado) > 0.5:
			return false # not laid out at the current width yet
	_min_cache = _medir_min_consola()
	return true

func _on_viewport_redimension() -> void:
	# Invalidate and refit: the cache is refilled by _process once the Column
	# has been laid out at the new width (1 frame of live-min fallback).
	_min_cache = Vector2.ZERO
	_refrescar_min_cache()
	_fit_menu()

## Uniform fit-scale of the menu column: s = min(1, vis_h/min_h, vis_w/min_w)
## clamped to >= 0.5, applied as Column.scale about its top-left pivot
## (the Column sits at Margen's top-left). When the content is scaled down
## (s < 1) the top-left pivot would pin the scaled content to the top-left
## (off-center on viewports shorter than the content), so the Column is
## additionally offset so the scaled visual box (min * s) is centered in the
## visible rect; at s = 1 the layout is left untouched. Both scale and
## position are re-applied every frame because container relayouts clobber
## them. Without a ScrollContainer the menu can never show scrollbars; when
## the content exceeds the viewport it is scaled down instead (never
## scroll).
func _fit_menu() -> void:
	var col := get_node_or_null("Margen/Column") as Control
	var vp := get_viewport()
	if col == null or vp == null:
		return
	# MarginContainer expands to the child min and centers the overflow when
	# the content is taller than the viewport (observed: Margen at y=-31.5
	# with 383 px of content in a 320 px viewport), clipping the header
	# above the viewport; pin it to the viewport top-left (safe-area insets
	# live in Margen's margins, not in its position) so the top-left
	# fit-scale maps every child inside the viewport.
	var margen := get_node_or_null("Margen") as Control
	if margen != null:
		margen.position = Vector2.ZERO
	var vr := vp.get_visible_rect()
	var vis := vr.size
	# Cached min (final console text): s and the centering offset are stable
	# while the console types. Until the cache is filled (first frames after
	# _ready/resize, before the Column is laid out at the current width) the
	# live min is used as a fallback, same as the pre-cache behavior.
	var m := _min_cache
	if m == Vector2.ZERO:
		m = col.get_combined_minimum_size()
	var s := 1.0
	if m.y > 0.0:
		s = minf(s, vis.y / m.y)
	if m.x > 0.0:
		s = minf(s, vis.x / m.x)
	s = clampf(s, 0.5, 1.0)
	col.scale = Vector2(s, s)
	# Centering (probe-verified): the pivot variant (pivot_offset = size/2)
	# was tried first and REJECTED — MarginContainer stretches the Column far
	# beyond its min (size.y 1283 vs min 388 measured), so scaling about
	# size/2 leaves the content ~112 px off-center at 844x390. The top-left
	# pivot is kept and the Column is offset instead so the scaled visual box
	# (m * s) is centered in the visible rect. Margen is pinned at the
	# viewport top-left (above), so its global position is the origin and
	# local == global; the offset is re-applied every frame like scale,
	# since relayouts clobber the position too. At s = 1 nothing is applied
	# (the container layout stays authoritative; s=1 look unchanged).
	if s < 1.0:
		col.position = vr.position + (vr.size - m * s) / 2.0

## Footer RÉCORD / KILLS / N.MÁX (3 columns): best results per stage
## (SaveManager):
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
	%RecVal.text = time_txt
	%KillsVal.text = "%04d" % max_kills
	%MaxVal.text = "N.%d" % max_level

func _process(delta: float) -> void:
	if _min_cache == Vector2.ZERO:
		_refrescar_min_cache() # fills as soon as the Column is laid out
	# Cursor del título (mock): parpadeo cada 0.5 s alternando la opacidad
	# (ver _cursor_encendido: la visibilidad sacaría el ColorRect del layout
	# del HBox y movería el menú entero).
	_cursor_t += delta
	if _cursor_t >= 0.5:
		_cursor_t = fmod(_cursor_t, 0.5)
		_cursor_encendido = not _cursor_encendido
		%Cursor.modulate.a = 1.0 if _cursor_encendido else 0.0
	# Writing effect: progressive characters of the boot console, row by
	# row (_consola_idx is the global character counter over the lefts).
	_fit_menu() # every frame: container relayouts clobber Column.scale;
	# re-applying the (cheap, idempotent) fit keeps it stable.
	if not _consola_lista:
		var total := _consola_total()
		if _consola_idx < total:
			_consola_t += delta
			if _consola_t >= RETARSO_CONSOLA:
				var objetivo := int((_consola_t - RETARSO_CONSOLA) * CPS_CONSOLA)
				objetivo = mini(objetivo, total)
				if objetivo > _consola_idx:
					_consola_idx = objetivo
					_aplicar_consola()
					if _consola_idx >= total:
						_consola_lista = true
	if _notice_t > 0.0:
		_notice_t -= delta
		if _notice_t <= 0.0:
			_notice.visible = false