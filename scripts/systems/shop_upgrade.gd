class_name ShopUpgrade
extends Resource
## Permanent upgrade of the Control Panel (Phase 4, S2): bought with
## crypto-bits and persisted in SaveManager under "shop_levels".

@export var id := ""
@export var nombre_clave := ""
@export var descripcion_clave := ""
@export var costo_base := 50
@export var escalado := 1.6
@export var stat := ""  # vida | dano | velocidad | iman
@export var max_niveles := 5


## Cost of going from `nivel` to `nivel + 1`.
func costo_para(nivel: int) -> int:
	return int(round(costo_base * pow(escalado, maxi(0, nivel))))
