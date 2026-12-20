class_name BarraSegmentada
extends Control
## Barra segmentada reutilizable (UI Kit v2 "SENTINEL.EXE", S3): segmento
## de 12 px y hueco de 3 px, bordes duros de píxel sin antialiasing.
## La usa la UI (HUD, panel de nivel, jefe) para VIDA, XP, ESCANEO,
## INFECCIÓN y barras de jefe. El color de relleno sigue el significado
## de la paleta (un color por significado: verde=VIDA, magenta=INFECCIÓN,
## cian=SISTEMA, …); el consumidor lo fija desde GameState.PALETTE.

const ANCHO_SEGMENTO := 12.0 # segmento del kit: 12 px
const HUECO := 3.0 # hueco del kit: 3 px
const ALTO := 8.0 # alto de la barra (proporción del segmento)

## Número total de segmentos (el 100 %).
@export var segmentos_total := 10
## Segmentos rellenos (0..segmentos_total); dispara redraw.
@export var segmentos_llenos := 0:
	set(v):
		segmentos_llenos = clampi(v, 0, segmentos_total)
		queue_redraw()
@export var color_relleno := Color("7CFF5B") # VIDA por defecto
@export var color_vacio := Color("1E2B45") # LÍNEA

func _ready() -> void:
	custom_minimum_size = Vector2(_ancho_total(), ALTO)

## Ancho total: segmentos + huecos entre ellos.
func _ancho_total() -> float:
	return segmentos_total * ANCHO_SEGMENTO + maxf(0.0, float(segmentos_total - 1)) * HUECO

## Fija el relleno por proporción 0..1 (atajo para barras de progreso).
func set_propcion(por_ciento: float) -> void:
	segmentos_llenos = int(round(clampf(por_ciento, 0.0, 1.0) * segmentos_total))

func _draw() -> void:
	var x := 0.0
	for i in segmentos_total:
		var c := color_relleno if i < segmentos_llenos else color_vacio
		draw_rect(Rect2(x, 0.0, ANCHO_SEGMENTO, ALTO), c)
		x += ANCHO_SEGMENTO + HUECO