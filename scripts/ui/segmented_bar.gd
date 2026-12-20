class_name SegmentedBar
extends Control
## Barra segmentada reutilizable (UI Kit v2 "SENTINEL.EXE", S3): segmento
## of 12 px and a 3 px gap, hard pixel borders without antialiasing.
## The UI uses it (HUD, level panel, boss) for HEALTH, XP, SCAN,
## INFECTION and boss bars. The fill color follows the palette meaning
## (one color per meaning: green=HEALTH, magenta=INFECTION,
## cyan=SYSTEM, ...); the consumer sets it from GameState.PALETTE.

const ANCHO_SEGMENTO := 12.0 # segmento del kit: 12 px
const HUECO := 3.0 # hueco del kit: 3 px
const ALTO := 8.0 # alto de la bar (proporción del segmento)

## Total number of segments (the 100 %).
@export var segmentos_total := 10
## Segmentos rellenos (0..segmentos_total); dispara redraw.
@export var segmentos_llenos := 0:
	set(v):
		segmentos_llenos = clampi(v, 0, segmentos_total)
		queue_redraw()
@export var color_relleno := Color("7CFF5B") # HEALTH por defecto
@export var color_vacio := Color("1E2B45") # LÍNEA

func _ready() -> void:
	custom_minimum_size = Vector2(_ancho_total(), ALTO)

## Ancho total: segmentos + huecos entre ellos.
func _ancho_total() -> float:
	return segmentos_total * ANCHO_SEGMENTO + maxf(0.0, float(segmentos_total - 1)) * HUECO

## Sets the fill by proportion 0..1 (shortcut for progress bars).
func set_proption(por_ciento: float) -> void:
	segmentos_llenos = int(round(clampf(por_ciento, 0.0, 1.0) * segmentos_total))

func _draw() -> void:
	var x := 0.0
	for i in segmentos_total:
		var c := color_relleno if i < segmentos_llenos else color_vacio
		draw_rect(Rect2(x, 0.0, ANCHO_SEGMENTO, ALTO), c)
		x += ANCHO_SEGMENTO + HUECO