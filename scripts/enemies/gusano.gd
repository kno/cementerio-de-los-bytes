extends EnemyBase
## Gusano: enemigo básico que persigue a SENTINEL.exe. Migra a la API común
## de EnemyBase (T6): vida, velocidad, daño contacto, animar walk/muerte
## (desintegración), pool, rejilla espacial y flags de élite. Lo gestiona un
## pool (PoolNodos): nunca se instancia ni libera en caliente.

## Estadísticas base del tipo (los usa el spawner de T7; el spawner actual
## pasa sus propios valores por iniciar()).
const ESTADISTICAS := {"vida": 20.0, "velocidad": 40.0, "dano_contacto": 10.0}

func _init() -> void:
	tipo = "gusano"
	nombre_clave = "ENEMIGO_GUSANO"
	id_sprites = "gusano"