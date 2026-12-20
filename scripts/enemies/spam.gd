extends EnemyBase
## Spam: enjambre rápido (S1). Poca health y muy rápida; aparece en grupos
## (el spawner de T7 la spawnea en lotes). Sin comportamiento especial:
## hereda la persecución de EnemyBase.

const ESTADISTICAS := {"health": 8.0, "speed": 85.0, "dano_contacto": 6.0}

func _init() -> void:
	tipo = "spam"
	nombre_clave = "ENEMY_SPAM"
	id_sprites = "spam"
	color_particulas = GameState.PALETTE.naranja