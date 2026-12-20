extends Node2D
## Projectile of PROYECTIL-mode weapons (Ping.exe, Sudo_Strike and
## Antivirus_Drone shots): straight flight with substeps (no tunneling at
## high delta), trail and glow in the weapon color. Hits via the spatial
## grid and applies damage with critical. Managed by a NodePool.
## Phase 2: receives WeaponStats from the weapon level plus the
## aggregated multipliers from the passives (damage, speed, penetration).

const PASO_MAX := 6.0
const ALCANCE := 420.0
const PUNTOS_ESTELA := 6
const RADIO_IMPACTO := 5.0

var _st: WeaponStats
var _dano_mult := 1.0
var _vel_mult := 1.0
var _pen_bonus := 0
var _dir := Vector2.RIGHT
var _grid: SpatialGrid
var _pool: NodePool
var _recorrido := 0.0
var _penetraciones := 0
var _acertados: Array[Node2D] = []
var _sprite: Sprite2D
var _brillo: Sprite2D
var _estela: Line2D
var _puntos := PackedVector2Array()
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	add_to_group("world")
	_rng.randomize() # valor por defecto; la run lo siembra con seed()
	_sprite = $Sprite
	_brillo = $Brillo
	_estela = $Estela
	_estela.top_level = true # los puntos van en coordenadas de world
	_estela.width = 1.5
	_estela.z_index = -1

## Called by GameState.new_run (group "world") with the run seed:
## critical rolls are deterministic in the check simulation.
func reseed(seed: int) -> void:
	_rng.seed = seed + 404

## Called by the Arsenal when firing. `texture` optional: the weapon's
## (texture_projectile); null keeps Ping.exe's.
func iniciar(pos: Vector2, dir: Vector2, stats: WeaponStats, dano_mult: float, \
		vel_mult: float, pen_bonus: int, grid: SpatialGrid, pool: NodePool, \
		texture: Texture2D = null) -> void:
	global_position = pos
	_dir = dir.normalized() if dir.length_squared() > 0.0 else Vector2.RIGHT
	_st = stats
	_dano_mult = dano_mult
	_vel_mult = vel_mult
	_pen_bonus = pen_bonus
	_grid = grid
	_pool = pool
	_recorrido = 0.0
	_penetraciones = stats.penetracion + pen_bonus
	_acertados.clear()
	_puntos = PackedVector2Array()
	_estela.points = _puntos
	var color: Color = stats.color
	_estela.default_color = Color(color.r, color.g, color.b, 0.45)
	_brillo.modulate = Color(color.r, color.g, color.b, 0.35)
	if texture != null:
		_sprite.texture = texture
		_brillo.texture = texture
	_sprite.rotation = _dir.angle()

func _process(delta: float) -> void:
	if _st == null or _grid == null:
		return
	# Substeps: the projectile never ignores enemies even at high delta.
	var restante := _st.speed * _vel_mult * delta
	while restante > 0.0:
		var paso := minf(PASO_MAX, restante)
		restante -= paso
		global_position += _dir * paso
		_recorrido += paso
		if _intentar_impacto():
			return
		if _recorrido >= ALCANCE:
			_return_()
			return
	_update_estela()

func _intentar_impacto() -> bool:
	var cerca: Array[Node2D] = _grid.consultar_circulo(global_position, RADIO_IMPACTO)
	for e in cerca:
		if e in _acertados or not e.has_method("receive_dano"):
			continue
		_acertados.append(e)
		var critico := _rng.randf() < _st.prob_critico
		var dano := _st.dano * _dano_mult * (_st.mult_critico if critico else 1.0)
		e.receive_dano(dano, critico)
		AudioManager.play_sfx("impacto", 2)
		var numeros := get_tree().get_first_node_in_group("numeros")
		if numeros != null:
			numeros.display(global_position, str(int(round(dano))), "critico" if critico else "normal")
		if _penetraciones <= 0:
			_return_()
			return true
		_penetraciones -= 1
	return false

func _update_estela() -> void:
	_puntos.insert(0, global_position) # PackedVector2Array no has push_front
	while _puntos.size() > PUNTOS_ESTELA:
		_puntos.remove_at(_puntos.size() - 1)
	_estela.points = _puntos

func _return_() -> void:
	_estela.points = PackedVector2Array()
	if _pool != null:
		_pool.return_(self)
	else:
		set_process(false)
		hide()