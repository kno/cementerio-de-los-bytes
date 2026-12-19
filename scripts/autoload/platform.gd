extends Node
## Helper de plataforma: centraliza las consultas a OS.has_feature().

func is_web() -> bool:
	return OS.has_feature("web")

func is_mobile() -> bool:
	return OS.has_feature("android") or OS.has_feature("ios")

func is_desktop() -> bool:
	return OS.has_feature("pc")

## Hay pantalla táctil (móvil o web en dispositivo táctil).
func has_touch() -> bool:
	return is_mobile() or DisplayServer.is_touchscreen_available()
