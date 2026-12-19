extends EnemyBase
## Spam: enjambre rápido (S1). Poca vida y muy rápida; aparece en grupos
## (el spawner de T7 la spawnea en lotes). Sin comportamiento especial:
## hereda la persecución de EnemyBase.

const ESTADISTICAS := {"vida": 8.0, "velocidad": 85.0, "dano_contacto": 6.0}

func _init() -> void:
	tipo = "spam"
	nombre_clave = "ENEMIGO_SPAM"
	id_sprites = "spam"
	color_particulas = GameState.PALETTE.naranja