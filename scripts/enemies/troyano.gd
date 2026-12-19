extends EnemyBase
## Troyano: tanque lento (S1). Mucha vida, poco daño por segundo pero golpea
## fuerte en el contacto. Silueta maciza rojo oscuro, ojos amarillos.
## Sin comportamiento especial: hereda la persecución de EnemyBase; el spawner
## (T7) lo usa como "muro" de las oleadas.

const ESTADISTICAS := {"vida": 120.0, "velocidad": 22.0, "dano_contacto": 16.0}

func _init() -> void:
	tipo = "troyano"
	nombre_clave = "ENEMIGO_TROYANO"
	id_sprites = "troyano"
	sfx_muerte = "explosion_troyano"
	sfx_muerte_prioridad = 3
	color_particulas = GameState.PALETTE.rojo