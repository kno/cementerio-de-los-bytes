class_name Stages
extends RefCounted
## Campaign stage catalog (T7, S6): fixed campaign order.
## Progressive unlocking and best results live in SaveManager.
## The .tres are generated with `godot --headless --path . -s tools/gen_stages.gd`.

const RUTAS: Array[String] = [
	"res://resources/stages/placa_base.tres",
	"res://resources/stages/disco_duro.tres",
	"res://resources/stages/nube.tres",
	"res://resources/stages/placa_base_corrupta.tres",
	"res://resources/stages/nucleo.tres",
]

static func cantidad() -> int:
	return RUTAS.size()

## StageData of stage `index`, or null if the index is invalid.
static func fetch(index: int) -> StageData:
	if index < 0 or index >= RUTAS.size():
		return null
	var res = load(RUTAS[index])
	return res as StageData