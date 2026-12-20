extends EnemyBase
## Ransomware: élite resistente con glow (S1/S2). Es élite por defecto
## (health x8, escala 1.5x, brillo): T7 lo usa como miniboss de stage. Al morir
## suelta bonus: emite bonus_soltado(posicion) para que T7 dé los
## crypto-bits / cofre (la lógica del drop es de T7, no de este script).

signal bonus_soltado(posicion: Vector2)

const ESTADISTICAS := {"health": 45.0, "speed": 30.0, "dano_contacto": 18.0}

func _init() -> void:
	type = "ransomware"
	name_clave = "ENEMY_RANSOMWARE"
	id_sprites = "ransomware"
	sfx_death_priority = 3
	color_particulas = GameState.PALETTE.amarillo

func reset(pos: Vector2, stats: Dictionary) -> void:
	# Élite por defecto: el spawner no has que request_it.
	var s := stats.duplicate()
	s["elite"] = true
	super.reset(pos, s)

func _morir_extra() -> void:
	# Señal para T7: soltar crypto-bits / cofre en esta posición.
	bonus_soltado.emit(global_position)
	AudioManager.play_sfx("crypto_bonus", 4)