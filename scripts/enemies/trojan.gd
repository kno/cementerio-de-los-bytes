extends EnemyBase
## Troyano: tanque lento (S1). Mucha health, poco daño por segundo pero golpea
## fuerte en el contacto. Silueta maciza rojo oscuro, ojos amarillos.
## Sin comportamiento especial: hereda la persecución de EnemyBase; el spawner
## (T7) lo usa como "muro" de las oleadas.

const ESTADISTICAS := {"health": 120.0, "speed": 22.0, "dano_contacto": 16.0}

func _init() -> void:
	tipo = "trojan"
	nombre_clave = "ENEMY_TROJAN"
	id_sprites = "trojan"
	sfx_muerte = "explosion_troyano"
	sfx_muerte_prioridad = 3
	color_particulas = GameState.PALETTE.rojo