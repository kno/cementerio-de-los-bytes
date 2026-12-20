extends EnemyBase
## Popup: appears and disappears cyclically (S1). While hidden it cannot be
## hit (off the grid) nor bothers by contact; on death it explodes into small
## area damage to the nearby player. Blocks space: T7 can spam it to block
## paths.
##
## Legibility (bugfix cementerio-bugfix-playtest2 S2): the player reported
## "los enemies desaparecen sin haberlos matado" — on the Cloud stage the roster
## is dominated by Popup and its cycle was perceived as a bug. The cycle is
## by design, so it is NOT removed: the hidden phase is now a semi-transparent
## GHOST (instead of invisible) and the last AVISO_PARPADEO seconds of the
## visible stretch blink, so the disappearance is predictable and visible.
## Mechanic intact: hidden = off the grid (intangible, no contact bother).

const CICLO_VISIBLE := 1.4 # visible seconds
const CICLO_OCULTO := 0.9 # hidden seconds (ghost)
const AVISO_PARPADEO := 0.45 # the last visible seconds blink (notice)
const ALFA_FANTASMA := 0.25 # sprite alpha while hidden
const ALFA_MIN_PARPADEO := 0.5 # the notice blink does not go below this alpha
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
	# Appear/disappear cycle: hidden = off the grid (intangible)
	# and semi-transparent ghost; the last AVISO_PARPADEO visible seconds
	# blink as notice of the next disappearance.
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
		_sprite.modulate.a = ALFA_FANTASMA # enters already as ghost (no solid frame)
		if _grid != null:
			_grid.remove(self)
		return
	if _cycle >= CICLO_VISIBLE - AVISO_PARPADEO:
		_sprite.modulate.a = _alfa_parpadeo()
	super._mover(delta)

## Alpha of the notice blink: 3 cycles down to ALFA_MIN_PARPADEO during the
## last AVISO_PARPADEO seconds of the visible stretch.
func _alfa_parpadeo() -> float:
	var t := clampf((_cycle - (CICLO_VISIBLE - AVISO_PARPADEO)) / AVISO_PARPADEO, 0.0, 1.0)
	return lerpf(1.0, ALFA_MIN_PARPADEO, absf(sin(t * PI * 3.0)))

func _morir_extra() -> void:
	# Explodes into small area damage (to the nearby player).
	var player := get_tree().get_first_node_in_group("player")
	if player != null and is_instance_valid(player) \
			and global_position.distance_squared_to(player.global_position) <= RADIO_EXPLOSION * RADIO_EXPLOSION:
		if player.has_method("receive_dano"):
			player.receive_dano(DANO_EXPLOSION)
	_particulas.amount = 34 # bigger burst on explode
	_particulas.initial_velocity_max = 95.0
	_particulas.restart()