class_name Palette
extends Resource
## Paleta fija del juego (UI Kit v2 "SENTINEL.EXE", aprobada por el usuario;
## sustituye a la paleta previa a la elección entre los 3 artboards de
## design/cementerio-grafico/). Todo el arte, el Theme y la UI deben use
## únicamente estos colores.
##
## Reglas del kit (documentadas en odd/tasks/cementerio-uikit-v2.md, S1):
## - Un significado por color: cada color significa una sola cosa (ver abajo).
## - Máximo dos acentos por pantalla fuera del campo de juego.
##
## Significados fijos del kit:
##   FONDO     #070A12  background (campo de juego, pantallas, overlays)
##   PANEL     #0C1424  background de paneles y cards
##   LÍNEA     #1E2B45  bordes y separadores (bisel de píxel duro, 1 px)
##   TEXTO     #E6EEFF  text legible
##   SISTEMA   #3DE0FF  acento de sistema/UI (cian): interactive, foco
##   HEALTH      #7CFF5B  health y curación (verde)
##   ALERTA    #FFC933  notices y advertencias (amarillo)
##   INFECTIÓN #FF3EC8  infección y parásitos (magenta)
##   CRÍTICO   #FF4D5E  daño crítico y peligro (rojo)
##
## Alias de compatibilidad (sin significado propio; se conservan para no
## romper consumidores existentes): blanco→text, gris→text,
## gris_oscuro→linea, cian_oscuro→linea, naranja→alerta (lo usa
## scripts/enemies/spam.gd, fuera del alcance de T1; pendiente de recorte).
## `negro` sólo para sombras de píxel. Los alias viejos verde_oscuro,
## magenta_oscuro y rojo_oscuro se eliminaron: ningún consumidor los usaba
## (el kit v2 los retira).

@export var background := Color("070A12")
@export var panel := Color("0C1424")
@export var linea := Color("1E2B45")
@export var text := Color("E6EEFF")
@export var cian := Color("3DE0FF") # SISTEMA
@export var verde := Color("7CFF5B") # HEALTH
@export var amarillo := Color("FFC933") # ALERTA
@export var magenta := Color("FF3EC8") # INFECTIÓN
@export var critico := Color("FF4D5E") # CRÍTICO
@export var rojo := Color("FF4D5E") # CRÍTICO (alias histórico)
# --- Alias de compatibilidad (ver docstring) ---
@export var blanco := Color("E6EEFF")
@export var gris := Color("E6EEFF")
@export var gris_oscuro := Color("1E2B45")
@export var cian_oscuro := Color("1E2B45")
@export var naranja := Color("FFC933") # ALERTA (alias de compatibilidad)
@export var negro := Color("000000") # sombras de píxel

## Devuelve all los colores de la paleta (para validate el límite de 16).
func colores() -> Array[Color]:
	return [background, panel, linea, text, cian, verde, amarillo, magenta, critico,
		rojo, blanco, gris, gris_oscuro, cian_oscuro, naranja, negro]