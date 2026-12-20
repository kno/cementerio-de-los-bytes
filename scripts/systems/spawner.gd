extends Node
## Spawner por tabla de oleadas (T7, S7): lee la StageData activa y sustituye
## la lógica hardcoded de la Fase 1. Tramo por minuto del reloj de la stage,
## roster con pesos, lotes (el Spam en grupos), densidad mínima, flags de élite
## y miniboss/boss programados. Curva authored fija (consenso del género: sin
## director adaptativo); la dificultad entre stages viene del multiplicador de
## stats de la StageData + el roster de cada tramo.
##
## Usa los pools por type (PoolsEnemigos): sin instantiate en caliente para
## enemies; cuando un sub-pool se agota, ese type no aparece hasta que alguno
## sea devuelto. El boss (una sola instancia por run) se instancia en su
## minuto programado.

signal miniboss_spawn(node: Node2D)
signal boss_spawn(node: Node2D)
## Cripto-bits ganados en la run (los acumula main.gd; los suelta el
## Ransomware al morir y los élites comunes al morir).
signal crypto_gained(cantidad: int)
## Notice de event guionizado (T8, S3): main.gd lo lleva al HUD (banner
## accesible) y al AudioManager (sfx + ducking).
signal event_notice(clave: String)

const RADIO_SPAWN := 210.0 # apenas fuera de la cámara vertical 180x320 (semidiagonal ≈ 184 px)
const DANO_CONTACTO_DEFECTO := 10.0
## Progresión intra-stage: los stats base del type se multiplican por esto.
const PROGRESION_HEALTH := [1.0, 1.6] # lerpf en dificultad 0..1
const PROGRESION_VELOCIDAD := [0.95, 1.1]
const PROGRESION_DANO := [1.0, 1.25]
## Cripto-bits por death (main.gd los guarda en SaveManager; tienda es fase 4).
const CRIPTO_RANSOMWARE := 20
const CRIPTO_ELITE := 5
## Tope de spawn forzado por densidad mínima (evita picos en un solo frame).
const MAX_FORZADO_POR_FRAME := 4
## Eventos guionizados (T8, S3): enfriamiento global entre events y ventana
## de segundo aleatorio (dentro del tramo) en el que se dispara cada clave.
const EVENTO_ENFRIAMIENTO := 45.0
const EVENTO_OFFSET_MIN := 12.0
const EVENTO_OFFSET_MAX := 48.0
## Infección (T8, S5): cada event sube +8 y cada death de élite +5; el
## spawner spawnea más rápido con infección alta (hasta +50 % a 100).
const INFECTION_POR_EVENTO := 8.0
const INFECTION_POR_MUERTA_ELITE := 5.0
const INFECTION_DIV_SPAWN := 200.0

## Etapa activa (la fija set_stage); null = spawner inerte.
var stage: StageData = null
## Dificultad 0..1 a lo largo de la stage (la expone para depuración).
var dificultad := 0.0

var _pool: PoolsEnemigos
var _grid: SpatialGrid
var _player: Node2D
var _acumulador := 0.0
var _rng := RandomNumberGenerator.new()
## Tipos spawnidos (recuento por type; lo usan depuración y el check).
var _types_spawnidos := {}
## Claves de miniboss ya spawnidos ("type@minuto") para no repetirlos.
var _miniboss_spawnados := {}
var _boss_spawnado := false
## Estadísticas base por type (cache: script del enemy -> ESTADISTICAS).
var _estadisticas := {}
## Eventos guionizados (T8, S3): instancia por clave, pendiente por
## disparar y programación por tramo (una vez por tramo active).
var _events := {} # clave -> EventoBase
var _events_pending: Array = [] # [{"clave": String, "time": float}]
var _events_programados := {} # minuto_desde -> true
var _ultimo_event := -999.0 # time de juego del último disparo (enfriamiento)

func configurar(pool: PoolsEnemigos, grid: SpatialGrid, player: Node2D) -> void:
	_pool = pool
	_grid = grid
	_player = player
	# Dependencias de los events (T8): el Pantallazo congela desde el pool;
	# Lluvia y Sobrecarga spawnean a través del propio spawner.
	if _events.has("pantallazo_azul"):
		_events["pantallazo_azul"].call("configurar", pool)
	if _events.has("lluvia_popups"):
		_events["lluvia_popups"].call("configurar", self)
	if _events.has("sobrecarga"):
		_events["sobrecarga"].call("configurar", self)

func _ready() -> void:
	add_to_group("world")
	_rng.randomize() # valor por defecto; la run lo siembra con seed()
	_build_events()

## Crea los tres events guionizados como hijos (Node "Eventos"), con su
## clave de tabla y name propio (tools/check_project.gd los inspecciona).
func _build_events() -> void:
	var container := Node.new()
	container.name = "Eventos"
	add_child(container)
	_events = {
		"pantallazo_azul": load("res://scripts/events/pantallazo_azul.gd").new(),
		"lluvia_popups": load("res://scripts/events/lluvia_popups.gd").new(),
		"sobrecarga": load("res://scripts/events/sobrecarga.gd").new(),
	}
	for clave in _events:
		var event: EventoBase = _events[clave]
		event.clave = str(clave)
		event.name = str(clave)
		container.add_child(event)

## Lo llama GameState.new_run (grupo "world") con la seed de la
## run: stream propio del spawner, determinista en la simulación del check.
func reseed(seed: int) -> void:
	_rng.seed = seed + 101

## Fija la StageData de la run (llamado por main.gd al iniciar).
func set_stage(new_stage: StageData) -> void:
	stage = new_stage
	_acumulador = 0.0
	_miniboss_spawnados.clear()
	_boss_spawnado = false
	# Eventos (T8): la programación es por stage; nada debe heredarse.
	_events_pending.clear()
	_events_programados.clear()
	_ultimo_event = -999.0
	for clave in _events:
		(_events[clave] as EventoBase).cancelar()

## Recuento de spawn por type (debug y tools/check_project.gd).
func types_spawnidos() -> Dictionary:
	return _types_spawnidos

func _process(delta: float) -> void:
	if _pool == null or _player == null or stage == null or not GameState.jugando():
		return
	dificultad = GameState.dificultad()
	var minuto := int(GameState.time / 60.0)
	var tramo: Dictionary = stage.tramo_en(minuto)
	if tramo.is_empty():
		return
	_programar_especiales(minuto, tramo)
	_programar_events(tramo)
	_procesar_events()
	# Spawn continuo: intervalo del tramo (ajustado por infección y events)
	# y lotes del roster (pesos).
	_acumulador += delta
	var intervalo := maxf(0.05, float(tramo.get("intervalo_spawn", 1.0)))
	# Infección (S5): a más infección, spawns más rápidos (hasta +50 % a 100).
	intervalo /= 1.0 + GameState.infection / INFECTION_DIV_SPAWN
	# Eventos (S3): efectos guionizados que alteran el spawn (p. ej. el
	# Pantallazo azul lo reduce a la mitad mientras está active).
	intervalo *= _modificador_spawn()
	var iteraciones := 0
	while _acumulador >= intervalo and iteraciones < 12:
		_acumulador -= intervalo
		iteraciones += 1
		_spawn_lote_roster(tramo)
	if _acumulador > intervalo * 4.0:
		_acumulador = intervalo * 4.0 # sin backlog tras una pausa
	# Densidad mínima: rellena la población hasta el mínimo del tramo.
	_rellenar_densidad(tramo)

## Entrada del roster elegida por peso (null si el roster es inválido).
func _choose_entrada_roster(roster: Array) -> Dictionary:
	var total_peso := 0.0
	for r in roster:
		total_peso += float(r.get("peso", 0.0))
	if total_peso <= 0.0:
		return {}
	var elegido: float = _rng.randf() * total_peso
	var acumulado := 0.0
	for r in roster:
		acumulado += float(r.get("peso", 0.0))
		if elegido <= acumulado:
			return r
	return roster[roster.size() - 1]

## Miniboss del tramo y boss de la stage, programados por minuto absoluto.
func _programar_especiales(minuto: int, tramo: Dictionary) -> void:
	var mb = tramo.get("miniboss", null)
	if mb is Dictionary and not mb.is_empty():
		var type_mb := str(mb.get("type", ""))
		var mmin := float(mb.get("minuto", minuto))
		var clave := type_mb + "@" + str(mmin)
		if GameState.time >= mmin * 60.0 and not _miniboss_spawnados.has(clave):
			_miniboss_spawnados[clave] = true
			spawn_miniboss(type_mb, maxi(1, int(mb.get("cantidad", 1))))
	var boss: Dictionary = stage.boss
	if not boss.is_empty() and not _boss_spawnado:
		if GameState.time >= float(boss.get("minuto", 0.0)) * 60.0:
			_boss_spawnado = true
			spawn_boss()

# --- Eventos guionizados (T8, S3) ---------------------------------------------

## Programa los events del tramo active (una vez por tramo): cada clave de
## `events` se dispara en un segundo aleatorio del tramo (determinista: usa
## el rng sembrado de la run). Las claves desconocidas se ignoran con
## notice (la tabla se valida en StageData.validate y tools/check_project.gd).
func _programar_events(tramo: Dictionary) -> void:
	var claves: Array = tramo.get("events", [])
	if claves.is_empty():
		return
	var mdesde := int(tramo.get("minuto_desde", 0))
	if _events_programados.has(mdesde):
		return
	_events_programados[mdesde] = true
	# Largo del tramo (hasta el siguiente o el fin de la stage) para no
	# pasarse de su ventana.
	var limite := float(mdesde + 1) * 60.0
	if stage != null:
		for t in stage.tramos:
			if t is Dictionary and int(t.get("minuto_desde", 0)) > mdesde:
				limite = float(int(t.get("minuto_desde", 0))) * 60.0
				break
	var margen := clampf(limite - float(mdesde) * 60.0 - 8.0, EVENTO_OFFSET_MIN + 1.0, EVENTO_OFFSET_MAX)
	for clave in claves:
		if not _events.has(str(clave)):
			push_warning("spawner: event desconocido en la tabla: " + str(clave))
			continue
		_events_pending.append({
			"clave": str(clave),
			"time": float(mdesde) * 60.0 + _rng.randf_range(EVENTO_OFFSET_MIN, margen),
		})

## Dispara los events pending cuyo segundo llegó, con enfriamiento global
## (nunca dos events solapados) y subida de infección (+10 por event).
func _procesar_events() -> void:
	if _events_pending.is_empty():
		return
	var ahora := GameState.time
	for i in range(_events_pending.size() - 1, -1, -1):
		var p: Dictionary = _events_pending[i]
		if ahora < float(p["time"]):
			continue
		var event: EventoBase = _events[str(p["clave"])]
		if event.active or ahora - _ultimo_event < EVENTO_ENFRIAMIENTO:
			p["time"] = ahora + 5.0 # reintento más tarde (enfriamiento/solape)
			continue
		_events_pending.remove_at(i)
		_ultimo_event = ahora
		GameState.add_infection(INFECTION_POR_EVENTO)
		event_notice.emit(str(p["clave"]))
		event.iniciar(event.duracion)

## Multiplicador de intervalo de spawn del event active (Pantallazo lo
## reduce a la mitad); 1.0 si no hay ningún event active.
func _modificador_spawn() -> float:
	for clave in _events:
		var event: EventoBase = _events[clave]
		if event.active:
			return event.modificador_spawn
	return 1.0

## Spawn para events guionizados (T8): `cantidad` unidades de `type`.
## Con `desde_arriba` caen sobre la cabeza del player (Lluvia de popups);
## si no, en el ring normal de cámara. Devuelve cuántos spawnearon
## (el sub-pool puede estar agotado).
func spawn_por_event(type: String, cantidad: int, desde_arriba := false) -> int:
	var hechos := 0
	for i in cantidad:
		var pos := Vector2.INF
		if desde_arriba and _player != null:
			pos = Vector2(
					_player.global_position.x + _rng.randf_range(-90.0, 90.0),
					_player.global_position.y - RADIO_SPAWN - 40.0 + _rng.randf_range(0.0, 50.0))
		if _spawnear(type, false, pos) != null:
			hechos += 1
	return hechos

## Un miniboss por tramo: `cantidad` élites del type (enjambre permitido).
func spawn_miniboss(type: String, cantidad: int) -> void:
	var primero: Node2D = null
	for i in cantidad:
		var n := _spawnear(type, true)
		if n == null:
			break
		if primero == null:
			primero = n
	if primero != null:
		miniboss_spawn.emit(primero)

## El boss de la stage (Kernel Corrupto en núcleo): instancia única por
## run, en su minuto programado.
func spawn_boss() -> void:
	var path := str(stage.boss.get("escena", ""))
	if path == "" or not ResourceLoader.exists(path):
		push_warning("spawner: escena de boss inválida: " + path)
		return
	var boss: Node2D = load(path).instantiate()
	# Contenedor: Enemigos de la run si existe; si no, el padre del spawner.
	var container: Node = get_parent().get_node_or_null("Enemigos")
	if container == null:
		container = get_parent()
	container.add_child(boss)
	var ang := _rng.randf() * TAU
	var pos := _player.global_position + Vector2.from_angle(ang) * (RADIO_SPAWN + 60.0)
	boss.call("reset", pos, {"grid": _grid, "player": _player})
	boss_spawn.emit(boss)

## Un lote del roster del tramo: type por peso, cantidad_lote unidades.
func _spawn_lote_roster(tramo: Dictionary) -> void:
	var roster: Array = tramo.get("roster", [])
	if roster.is_empty():
		return
	var r: Dictionary = _choose_entrada_roster(roster)
	if r.is_empty():
		return
	var lote := maxi(1, int(r.get("cantidad_lote", 1)))
	for i in lote:
		_spawnear(str(r.get("type", "")), bool(r.get("elite", false)))

## Rellena hasta densidad_min del tramo (una unidad por iteración, con tope
## por frame para evitar picos). En la simulación del check (sin deaths) la
## población sube hasta el mínimo del tramo active.
func _rellenar_densidad(tramo: Dictionary) -> void:
	var minimo := int(float(tramo.get("densidad_min", 0.0)))
	var roster: Array = tramo.get("roster", [])
	var forzado := 0
	while _pool.active < minimo and forzado < MAX_FORZADO_POR_FRAME:
		var r: Dictionary = _choose_entrada_roster(roster)
		if r.is_empty() or _spawnear(str(r.get("type", "")), bool(r.get("elite", false))) == null:
			return
		forzado += 1

## Spawn con las ESTADISTICAS del type + multiplicadores de la stage +
## progresión intra-stage. `posicion` INF = ring normal de cámara (los
## events pueden forzar la posición, p. ej. la lluvia desde arriba).
## Devuelve el node (o null si el sub-pool está agotado).
func _spawnear(type: String, elite: bool, posicion := Vector2.INF) -> Node2D:
	if _pool == null:
		return null
	var n: Node2D = _pool.request(type)
	if n == null:
		return null # sub-pool agotado: sin instantiate en caliente
	var est := _estadisticas_de(type)
	var health_factor := lerpf(PROGRESION_HEALTH[0], PROGRESION_HEALTH[1], dificultad) * float(stage.mult_health)
	var factor_vel := lerpf(PROGRESION_VELOCIDAD[0], PROGRESION_VELOCIDAD[1], dificultad) * float(stage.mult_speed)
	var factor_dano := lerpf(PROGRESION_DANO[0], PROGRESION_DANO[1], dificultad) * float(stage.mult_dano)
	var pos := _posicion_spawn() if posicion == Vector2.INF else posicion
	n.call("reset", pos, {
		"health": float(est.get("health", 20.0)) * health_factor,
		"speed": float(est.get("speed", 40.0)) * factor_vel,
		"dano_contacto": float(est.get("dano_contacto", DANO_CONTACTO_DEFECTO)) * factor_dano,
		"grid": _grid,
		"player": _player,
		"pool": _pool_of(type),
		"elite": elite,
	})
	_conectar_recompensas(n, type, elite)
	_types_spawnidos[type] = int(_types_spawnidos.get(type, 0)) + 1
	return n

## Sub-pool concreto del type (el enemy se devuelve a él al morir).
func _pool_of(type: String) -> PoolNodos:
	for type_pool in _pool.types():
		if str(type_pool) == type:
			return _pool.get_node_or_null("Pool_" + str(type)) as PoolNodos
	return null

## Recompensas de crypto-bits: el Ransomware suelta bonus al morir (señal
## propia de T6) y cualquier élite common cuenta al morir (señal death).
## Conexiones persistentes (los nodes del pool se reutilizan): una sola vez.
func _conectar_recompensas(n: Node2D, type: String, elite: bool) -> void:
	if type == "ransomware" and n.has_signal("bonus_soltado") \
			and not n.is_connected("bonus_soltado", _on_bonus_ransomware):
		n.connect("bonus_soltado", _on_bonus_ransomware)
	if elite and not n.is_connected("death", _on_death_elite):
		n.connect("death", _on_death_elite)

func _on_bonus_ransomware(_posicion: Vector2) -> void:
	crypto_gained.emit(CRIPTO_RANSOMWARE)

func _on_death_elite(_type: String, _posicion: Vector2, es_elite: bool) -> void:
	if es_elite:
		crypto_gained.emit(CRIPTO_ELITE)
		# Infección (T8, S5): cada élite que muere libera corrupción (+6).
		GameState.add_infection(INFECTION_POR_MUERTA_ELITE)

## Estadísticas base del type (constante ESTADISTICAS de su script).
func _estadisticas_de(type: String) -> Dictionary:
	if _estadisticas.has(type):
		return _estadisticas[type]
	var path := "res://scenes/worm.tscn" if type == "worm" else "res://scenes/enemies/%s.tscn" % type
	var est: Dictionary = {}
	if ResourceLoader.exists(path):
		var escena = load(path)
		var script = escena.get_script() if escena != null else null
		if script != null:
			est = script.get_script_constant_map().get("ESTADISTICAS", {})
	_estadisticas[type] = est
	return est

## Posición fuera de la cámara, alrededor del player.
func _posicion_spawn() -> Vector2:
	var ang := _rng.randf() * TAU
	var radius := RADIO_SPAWN + _rng.randf_range(0.0, 50.0)
	return _player.global_position + Vector2.from_angle(ang) * radius