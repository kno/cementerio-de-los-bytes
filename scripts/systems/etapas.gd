class_name Etapas
extends RefCounted
## Catálogo de etapas de la campaña (T7, S6): orden fijo de la campaña.
## El desbloqueo progresivo y los mejores resultados viven en SaveManager.
## Los .tres se generan con `godot --headless --path . -s tools/gen_stages.gd`.

const RUTAS: Array[String] = [
	"res://resources/stages/placa_base.tres",
	"res://resources/stages/disco_duro.tres",
	"res://resources/stages/nube.tres",
	"res://resources/stages/placa_base_corrupta.tres",
	"res://resources/stages/nucleo.tres",
]

static func cantidad() -> int:
	return RUTAS.size()

## StageData de la etapa `indice`, o null si el índice es inválido.
static func obtener(indice: int) -> StageData:
	if indice < 0 or indice >= RUTAS.size():
		return null
	var res = load(RUTAS[indice])
	return res as StageData