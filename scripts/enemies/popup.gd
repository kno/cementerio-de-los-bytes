extends EnemyBase
## Popup: aparece y desaparece cíclicamente (S1). Mientras está hidden no se
## le puede dar (fuera de la rejilla) ni molesta por contacto; al morir
## explota en daño pequeño en área al player cercano. Bloquea espacio:
## T7 puede spamiarlo para tapar paths.
##
## Legibilidad (bugfix cementerio-bugfix-playtest2 S2): el player reportó
## "los enemies desaparecen sin haberlos matado" — en la stage Nube el roster
## está dominado por Popup y su cycle se percibía como bug. El cycle es por
## diseño, así que NO se elimina: la fase oculta ahora es un FANTASMA
## semitransparente (en vez de invisible) y los últimos AVISO_PARPADEO
## segundos del tramo visible parpadean, para que la desaparición sea
## predecible y visible. Mecánica intacta: hidden = fuera de la rejilla
## (intangible, no molesta por contacto).

const CICLO_VISIBLE := 1.4 # segundos visible
const CICLO_OCULTO := 0.9 # segundos hidden (fantasma)
const AVISO_PARPADEO := 0.45 # los últimos segundos visibles parpadean (notice)
const ALFA_FANTASMA := 0.25 # alfa del sprite mientras está hidden
const ALFA_MIN_PARPADEO := 0.5 # el parpadeo de notice no kill de este alfa
const RADIO_EXPLOSION := 34.0
const DANO_EXPLOSION := 8.0

const ESTADISTICAS := {"health": 26.0, "speed": 34.0, "dano_contacto": 12.0}

var _cycle := 0.0
var _hidden := false

func _init() -> void:
	type = "popup"
	name_clave = "ENEMY_POPUP"
	id_sprites = "popup"
	sfx_death = "explota_popup"
	sfx_death_priority = 3
	color_particulas = GameState.PALETTE.amarillo

func reset(pos: Vector2, stats: Dictionary) -> void:
	super.reset(pos, stats)
	_cycle = 0.0
	_hidden = false
	_sprite.visible = true
	_sprite.modulate.a = 1.0

func _mover(delta: float) -> void:
	# Ciclo aparición/desaparición: hidden = fuera de la rejilla (intangible)
	# y fantasma semitransparente; los últimos AVISO_PARPADEO segundos visibles
	# parpadean como notice de la próxima desaparición.
	_cycle += delta
	if _hidden:
		_sprite.modulate.a = ALFA_FANTASMA
		if _cycle >= CICLO_OCULTO:
			_hidden = false
			_cycle = 0.0
			_sprite.modulate.a = 1.0
			_sprite.play("walk")
			if _grid != null:
				_grid.register(self)
			AudioManager.play_sfx("aparicion_popup", 3)
		return
	if _cycle >= CICLO_VISIBLE:
		_hidden = true
		_cycle = 0.0
		_sprite.modulate.a = ALFA_FANTASMA # entra ya como fantasma (sin frame sólido)
		if _grid != null:
			_grid.remove(self)
		return
	if _cycle >= CICLO_VISIBLE - AVISO_PARPADEO:
		_sprite.modulate.a = _alfa_parpadeo()
	super._mover(delta)

## Alfa del parpadeo de notice: 3 killdas a ALFA_MIN_PARPADEO durante los
## últimos AVISO_PARPADEO segundos del tramo visible.
func _alfa_parpadeo() -> float:
	var t := clampf((_cycle - (CICLO_VISIBLE - AVISO_PARPADEO)) / AVISO_PARPADEO, 0.0, 1.0)
	return lerpf(1.0, ALFA_MIN_PARPADEO, absf(sin(t * PI * 3.0)))

func _morir_extra() -> void:
	# Explota en daño pequeño en área (al player cercano).
	var player := get_tree().get_first_node_in_group("player")
	if player != null and is_instance_valid(player) \
			and global_position.distance_squared_to(player.global_position) <= RADIO_EXPLOSION * RADIO_EXPLOSION:
		if player.has_method("receive_dano"):
			player.receive_dano(DANO_EXPLOSION)
	_particulas.amount = 34 # estallido mayor al explotar
	_particulas.initial_velocity_max = 95.0
	_particulas.restart()