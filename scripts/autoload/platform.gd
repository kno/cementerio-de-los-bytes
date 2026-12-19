extends Node
## Helper de plataforma: centraliza las consultas a OS.has_feature().

## Detección de pantalla táctil cacheada en _ready(): en el export Web, OS
## no tiene las features android/ios y DisplayServer.is_touchscreen_available()
## no refleja el táctil del navegador, así que se consulta
## navigator.maxTouchPoints vía JavaScriptBridge (con guarda para entornos
## sin el singleton, p. ej. headless). Bugfix táctil web T9/S1-S2.
var _touch_cache := false
var _cache_listo := false

func _ready() -> void:
	if is_web():
		_touch_cache = _max_touch_points_web() > 0 or DisplayServer.is_touchscreen_available()
	_cache_listo = true

## navigator.maxTouchPoints en web; 0 si no hay JavaScriptBridge o el eval
## no devuelve valor (guarda: nunca se lanza fuera de Web).
func _max_touch_points_web() -> int:
	var jsb = Engine.get_singleton("JavaScriptBridge")
	if jsb == null:
		return 0
	var puntos = jsb.eval("navigator.maxTouchPoints")
	if puntos == null:
		return 0
	return int(puntos)

func is_web() -> bool:
	return OS.has_feature("web")

func is_mobile() -> bool:
	return OS.has_feature("android") or OS.has_feature("ios")

func is_desktop() -> bool:
	return OS.has_feature("pc")

## Hay pantalla táctil (móvil, o web con puntos táctiles en el navegador).
## En headless/escritorio sin táctil devuelve false.
func has_touch() -> bool:
	if _cache_listo:
		return _touch_cache
	return is_mobile() or DisplayServer.is_touchscreen_available()
