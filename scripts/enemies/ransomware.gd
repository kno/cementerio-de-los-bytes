extends EnemyBase
## Ransomware: élite resistente con glow (S1/S2). Es élite por defecto
## (vida x8, escala 1.5x, brillo): T7 lo usa como miniboss de etapa. Al morir
## suelta bonus: emite bonus_soltado(posicion) para que T7 dé los
## cripto-bits / cofre (la lógica del drop es de T7, no de este script).

signal bonus_soltado(posicion: Vector2)

const ESTADISTICAS := {"vida": 45.0, "velocidad": 30.0, "dano_contacto": 18.0}

func _init() -> void:
	tipo = "ransomware"
	nombre_clave = "ENEMIGO_RANSOMWARE"
	id_sprites = "ransomware"
	sfx_muerte_prioridad = 3
	color_particulas = GameState.PALETTE.amarillo

func reset(pos: Vector2, stats: Dictionary) -> void:
	# Élite por defecto: el spawner no tiene que pedirlo.
	var s := stats.duplicate()
	s["elite"] = true
	super.reset(pos, s)

func _morir_extra() -> void:
	# Señal para T7: soltar cripto-bits / cofre en esta posición.
	bonus_soltado.emit(global_position)
	AudioManager.play_sfx("cripto_bonus", 4)