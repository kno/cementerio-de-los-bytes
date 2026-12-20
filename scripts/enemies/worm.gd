extends EnemyBase
## Gusano: enemy básico que persigue a SENTINEL.exe. Migra a la API común
## de EnemyBase (T6): health, speed, daño contacto, animar walk/death
## (desintegración), pool, rejilla espacial y flags de élite. Lo gestiona un
## pool (PoolNodos): nunca se instancia ni libera en caliente.

## Estadísticas base del tipo (los usa el spawner de T7; el spawner actual
## pasa sus propios valores por iniciar()).
const ESTADISTICAS := {"health": 20.0, "speed": 40.0, "dano_contacto": 10.0}

func _init() -> void:
	tipo = "worm"
	nombre_clave = "ENEMY_WORM"
	id_sprites = "worm"