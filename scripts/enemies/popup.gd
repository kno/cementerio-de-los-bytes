extends EnemyBase
## Popup: aparece y desaparece cíclicamente (S1). Mientras está oculto no se
## le puede dar (fuera de la rejilla) ni molesta por contacto; al morir
## explota en daño pequeño en área al jugador cercano. Bloquea espacio:
## T7 puede spamiarlo para tapar rutas.

const CICLO_VISIBLE := 1.4 # segundos visible
const CICLO_OCULTO := 0.9 # segundos oculto
const RADIO_EXPLOSION := 34.0
const DANO_EXPLOSION := 8.0

const ESTADISTICAS := {"vida": 26.0, "velocidad": 34.0, "dano_contacto": 12.0}

var _ciclo := 0.0
var _oculto := false

func _init() -> void:
	tipo = "popup"
	nombre_clave = "ENEMIGO_POPUP"
	id_sprites = "popup"
	sfx_muerte = "explota_popup"
	sfx_muerte_prioridad = 3
	color_particulas = GameState.PALETTE.amarillo

func reset(pos: Vector2, stats: Dictionary) -> void:
	super.reset(pos, stats)
	_ciclo = 0.0
	_oculto = false
	_sprite.visible = true

func _mover(delta: float) -> void:
	# Ciclo aparición/desaparición: oculto = fuera de la rejilla y oculto.
	_ciclo += delta
	if _oculto:
		if _ciclo >= CICLO_OCULTO:
			_oculto = false
			_ciclo = 0.0
			_sprite.visible = true
			_sprite.play("walk")
			if _grid != null:
				_grid.registrar(self)
			AudioManager.play_sfx("aparicion_popup", 3)
		return
	if _ciclo >= CICLO_VISIBLE:
		_oculto = true
		_ciclo = 0.0
		_sprite.visible = false
		if _grid != null:
			_grid.quitar(self)
		return
	super._mover(delta)

func _morir_extra() -> void:
	# Explota en daño pequeño en área (al jugador cercano).
	var jugador := get_tree().get_first_node_in_group("jugador")
	if jugador != null and is_instance_valid(jugador) \
			and global_position.distance_squared_to(jugador.global_position) <= RADIO_EXPLOSION * RADIO_EXPLOSION:
		if jugador.has_method("recibir_dano"):
			jugador.recibir_dano(DANO_EXPLOSION)
	_particulas.amount = 34 # estallido mayor al explotar
	_particulas.initial_velocity_max = 95.0
	_particulas.restart()