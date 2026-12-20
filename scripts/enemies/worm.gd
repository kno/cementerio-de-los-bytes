extends EnemyBase
## Worm: basic enemy that pursues SENTINEL.exe. Migrates to the common
## EnemyBase API (T6): health, speed, contact damage, walk/death animation
## (disintegration), pool, spatial grid and elite flags. Managed by a pool
## (NodePool): never instantiated or freed in hot paths.

## Base stats of the type (used by the T7 spawner; the current spawner
## passes its own values via iniciar()).
const ESTADISTICAS := {"health": 20.0, "speed": 40.0, "dano_contacto": 10.0}

func _init() -> void:
	type = "worm"
	name_clave = "ENEMY_WORM"
	id_sprites = "worm"