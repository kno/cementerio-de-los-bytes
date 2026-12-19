extends Control
## Splash de arranque (scenes/boot.tscn; reservado para el splash de fases
## posteriores). Godot no auto-traduce el text de las escenas, así que el
## título se resuelve con tr() en runtime (bugfix cementerio-bugfix-playtest2 S1).

func _ready() -> void:
	$Titulo.text = tr("GAME_TITLE")