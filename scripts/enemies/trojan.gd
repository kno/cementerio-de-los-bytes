extends EnemyBase
## Trojan: slow tank (S1). Lots of health, low damage per second but hits
## hard on contact. Solid dark-red silhouette, yellow eyes.
## No special behavior: inherits the pursuit from EnemyBase; the spawner
## (T7) uses it as the "wall" of the waves.

const ESTADISTICAS := {"health": 120.0, "speed": 22.0, "dano_contacto": 16.0}

func _init() -> void:
	type = "trojan"
	name_clave = "ENEMY_TROJAN"
	id_sprites = "trojan"
	sfx_death = "explosion_trojan"
	sfx_death_priority = 3
	color_particulas = GameState.PALETTE.rojo