extends EnemyBase
## Spam: fast swarm (S1). Low health and very fast; appears in groups
## (the T7 spawner spawns it in batches). No special behavior:
## inherits the pursuit from EnemyBase.

const ESTADISTICAS := {"health": 8.0, "speed": 85.0, "dano_contacto": 6.0}

func _init() -> void:
	type = "spam"
	name_clave = "ENEMY_SPAM"
	id_sprites = "spam"
	color_particulas = GameState.PALETTE.naranja