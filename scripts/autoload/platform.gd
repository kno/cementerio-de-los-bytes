extends Node
## Platform helper: centralizes OS.has_feature() queries.

## Touchscreen detection cached in _ready(): in the Web export OS lacks the
## android/ios features and DisplayServer.is_touchscreen_available() does not
## reflect the browser touchscreen, so navigator.maxTouchPoints is queried via
## JavaScriptBridge (guarded for environments without the singleton, e.g.
## headless). Web touch bugfix T9/S1-S2.
var _touch_cache := false
var _cache_listo := false

func _ready() -> void:
	if is_web():
		_touch_cache = _max_touch_points_web() > 0 or DisplayServer.is_touchscreen_available()
	_cache_listo = true

## navigator.maxTouchPoints on web; 0 when JavaScriptBridge is missing or the
## eval returns no value (guard: never throws outside Web).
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

## True when a touchscreen is present (mobile, or web with browser touch
## points). Returns false on headless/touchless desktop.
func has_touch() -> bool:
	if _cache_listo:
		return _touch_cache
	return is_mobile() or DisplayServer.is_touchscreen_available()
