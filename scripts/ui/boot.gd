extends Control
## Boot splash (scenes/boot.tscn; reserved for the splash of later
## phases). Godot does not auto-translate scene text, so the
## title is resolved with tr() at runtime (cemetery bugfix-playtest2 S1).

func _ready() -> void:
	$Title.text = tr("GAME_TITLE")