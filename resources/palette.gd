class_name Palette
extends Resource
## Paleta fija del juego (máx. 16 colores). Todo el arte, el Theme y la UI
## deben usar únicamente estos colores.

@export var fondo := Color("0B0F1A")
@export var panel := Color("141B2E")
@export var gris_oscuro := Color("2A3350")
@export var gris := Color("8A94A8")
@export var blanco := Color("E8F0FF")
@export var verde := Color("39FF14")
@export var verde_oscuro := Color("0F7A12")
@export var cian := Color("00E5FF")
@export var cian_oscuro := Color("007F94")
@export var magenta := Color("FF2BD6")
@export var magenta_oscuro := Color("8A1675")
@export var amarillo := Color("FFD400")
@export var naranja := Color("FF8A00")
@export var rojo := Color("FF3B30")
@export var rojo_oscuro := Color("8A1F1A")
@export var negro := Color("000000")

## Devuelve todos los colores de la paleta (para validar el límite de 16).
func colores() -> Array[Color]:
	return [fondo, panel, gris_oscuro, gris, blanco, verde, verde_oscuro, cian,
		cian_oscuro, magenta, magenta_oscuro, amarillo, naranja, rojo, rojo_oscuro, negro]
