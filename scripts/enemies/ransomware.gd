extends EnemyBase
## Ransomware: resistant elite with glow (S1/S2). It is elite by default
## (health x8, scale 1.5x, glow): T7 uses it as a stage miniboss. On death
## it drops bonuses: it emits bonus_soltado(posicion) so T7 can grant the
## crypto-bits / chest (the drop logic belongs to T7, not this script).

signal bonus_soltado(posicion: Vector2)

const ESTADISTICAS := {"health": 45.0, "speed": 30.0, "dano_contacto": 18.0}

func _init() -> void:
	type = "ransomware"
	name_clave = "ENEMY_RANSOMWARE"
	id_sprites = "ransomware"
	sfx_death_priority = 3
	color_particulas = GameState.PALETTE.amarillo

func reset(pos: Vector2, stats: Dictionary) -> void:
	# Elite by default: the spawner has no need to request it.
	var s := stats.duplicate()
	s["elite"] = true
	super.reset(pos, s)

func _morir_extra() -> void:
	# Signal for T7: drop crypto-bits / chest at this position.
	bonus_soltado.emit(global_position)
	AudioManager.play_sfx("crypto_bonus", 4)