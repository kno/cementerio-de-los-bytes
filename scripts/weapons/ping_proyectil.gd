extends Node2D
## Proyectil de las armas modo PROYECTIL (Ping.exe, Sudo_Strike y disparos del
## Antivirus_Drone): vuelo recto con subpasos (sin tunneling a delta alto),
## estela y brillo del color del arma. Impacta vía rejilla espacial y aplica
## daño con crítico. Lo gestiona un PoolNodos.
## Fase 2: recibe WeaponStats del nivel del arma más los multiplicadores
## agregados de los pasivos (daño, velocidad, penetración).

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
var _pool: PoolNodos
var _recorrido := 0.0
var _penetraciones := 0
var _acertados: Array[Node2D] = []
var _sprite: Sprite2D
var _brillo: Sprite2D
var _estela: Line2D
var _puntos := PackedVector2Array()
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	add_to_group("mundo")
	_rng.randomize() # valor por defecto; la partida lo siembra con sembrar()
	_sprite = $Sprite
	_brillo = $Brillo
	_estela = $Estela
	_estela.top_level = true # los puntos van en coordenadas de mundo
	_estela.width = 1.5
	_estela.z_index = -1

## Lo llama GameState.nueva_partida (grupo "mundo") con la semilla de la
## partida: las tiradas de crítico son deterministas en la simulación del check.
func sembrar(semilla: int) -> void:
	_rng.seed = semilla + 404

## Lo llama el Arsenal al disparar. `textura` opcional: la del arma
## (textura_proyectil); null conserva la de Ping.exe.
func iniciar(pos: Vector2, dir: Vector2, stats: WeaponStats, dano_mult: float, \
		vel_mult: float, pen_bonus: int, grid: SpatialGrid, pool: PoolNodos, \
		textura: Texture2D = null) -> void:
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
	if textura != null:
		_sprite.texture = textura
		_brillo.texture = textura
	_sprite.rotation = _dir.angle()

func _process(delta: float) -> void:
	if _st == null or _grid == null:
		return
	# Subpasos: el proyectil nunca ignora enemigos aunque el delta sea alto.
	var restante := _st.velocidad * _vel_mult * delta
	while restante > 0.0:
		var paso := minf(PASO_MAX, restante)
		restante -= paso
		global_position += _dir * paso
		_recorrido += paso
		if _intentar_impacto():
			return
		if _recorrido >= ALCANCE:
			_devolver()
			return
	_actualizar_estela()

func _intentar_impacto() -> bool:
	var cerca: Array[Node2D] = _grid.consultar_circulo(global_position, RADIO_IMPACTO)
	for e in cerca:
		if e in _acertados or not e.has_method("recibir_dano"):
			continue
		_acertados.append(e)
		var critico := _rng.randf() < _st.prob_critico
		var dano := _st.dano * _dano_mult * (_st.mult_critico if critico else 1.0)
		e.recibir_dano(dano, critico)
		AudioManager.play_sfx("impacto", 2)
		var numeros := get_tree().get_first_node_in_group("numeros")
		if numeros != null:
			numeros.mostrar(global_position, str(int(round(dano))), "critico" if critico else "normal")
		if _penetraciones <= 0:
			_devolver()
			return true
		_penetraciones -= 1
	return false

func _actualizar_estela() -> void:
	_puntos.insert(0, global_position) # PackedVector2Array no tiene push_front
	while _puntos.size() > PUNTOS_ESTELA:
		_puntos.remove_at(_puntos.size() - 1)
	_estela.points = _puntos

func _devolver() -> void:
	_estela.points = PackedVector2Array()
	if _pool != null:
		_pool.devolver(self)
	else:
		set_process(false)
		hide()