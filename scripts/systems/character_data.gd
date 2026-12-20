class_name CharacterData
extends Resource
## Playable character (Phase 4, T17): stat multipliers, sprite tint and
## unlock cost in crypto-bits. Persisted via SaveManager ("character" and
## "characters_unlocked").

@export var id := ""
@export var nombre_clave := ""
@export var descripcion_clave := ""
@export var vida_mult := 1.0
@export var dano_mult := 1.0
@export var velocidad_mult := 1.0
@export var magnet_mult := 1.0
@export var tinte := "#39FF14"
@export var costo_desbloqueo := 0
