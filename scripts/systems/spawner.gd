extends Node
## Spawner por tabla de oleadas (T7, S7): lee la StageData activa y sustituye
## la lógica hardcoded de la Fase 1. Tramo por minuto del reloj de la etapa,
## roster con pesos, lotes (el Spam en grupos), densidad mínima, flags de élite
## y miniboss/jefe programados. Curva authored fija (consenso del género: sin
## director adaptativo); la dificultad entre etapas viene del multiplicador de
## stats de la StageData + el roster de cada tramo.
##
## Usa los pools por tipo (PoolsEnemigos): sin instantiate en caliente para
## enemigos; cuando un sub-pool se agota, ese tipo no aparece hasta que alguno
## sea devuelto. El jefe (una sola instancia por partida) se instancia en su
## minuto programado.

signal miniboss_spawn(nodo: Node2D)
signal jefe_spawn(nodo: Node2D)
## Cripto-bits ganados en la partida (los acumula main.gd; los suelta el
## Ransomware al morir y los élites comunes al morir).
signal cripto_ganado(cantidad: int)
## Aviso de evento guionizado (T8, S3): main.gd lo lleva al HUD (banner
## accesible) y al AudioManager (sfx + ducking).
signal evento_aviso(clave: String)

const RADIO_SPAWN := 210.0 # apenas fuera de la cámara vertical 180x320 (semidiagonal ≈ 184 px)
const DANO_CONTACTO_DEFECTO := 10.0
## Progresión intra-etapa: los stats base del tipo se multiplican por esto.
const PROGRESION_VIDA := [1.0, 1.6] # lerpf en dificultad 0..1
const PROGRESION_VELOCIDAD := [0.95, 1.1]
const PROGRESION_DANO := [1.0, 1.25]
## Cripto-bits por muerte (main.gd los guarda en SaveManager; tienda es fase 4).
const CRIPTO_RANSOMWARE := 20
const CRIPTO_ELITE := 5
## Tope de spawn forzado por densidad mínima (evita picos en un solo frame).
const MAX_FORZADO_POR_FRAME := 4
## Eventos guionizados (T8, S3): enfriamiento global entre eventos y ventana
## de segundo aleatorio (dentro del tramo) en el que se dispara cada clave.
const EVENTO_ENFRIAMIENTO := 45.0
const EVENTO_OFFSET_MIN := 12.0
const EVENTO_OFFSET_MAX := 48.0
## Infección (T8, S5): cada evento sube +8 y cada muerte de élite +5; el
## spawner spawnea más rápido con infección alta (hasta +50 % a 100).
const INFECCION_POR_EVENTO := 8.0
const INFECCION_POR_MUERTA_ELITE := 5.0
const INFECCION_DIV_SPAWN := 200.0

## Etapa activa (la fija establecer_etapa); null = spawner inerte.
var etapa: StageData = null
## Dificultad 0..1 a lo largo de la etapa (la expone para depuración).
var dificultad := 0.0

var _pool: PoolsEnemigos
var _grid: SpatialGrid
var _jugador: Node2D
var _acumulador := 0.0
var _rng := RandomNumberGenerator.new()
## Tipos spawnidos (recuento por tipo; lo usan depuración y el check).
var _tipos_spawnidos := {}
## Claves de miniboss ya spawnidos ("tipo@minuto") para no repetirlos.
var _miniboss_spawnados := {}
var _jefe_spawnado := false
## Estadísticas base por tipo (cache: script del enemigo -> ESTADISTICAS).
var _estadisticas := {}
## Eventos guionizados (T8, S3): instancia por clave, pendiente por
## disparar y programación por tramo (una vez por tramo activo).
var _eventos := {} # clave -> EventoBase
var _eventos_pendientes: Array = [] # [{"clave": String, "tiempo": float}]
var _eventos_programados := {} # minuto_desde -> true
var _ultimo_evento := -999.0 # tiempo de juego del último disparo (enfriamiento)

func configurar(pool: PoolsEnemigos, grid: SpatialGrid, jugador: Node2D) -> void:
	_pool = pool
	_grid = grid
	_jugador = jugador
	# Dependencias de los eventos (T8): el Pantallazo congela desde el pool;
	# Lluvia y Sobrecarga spawnean a través del propio spawner.
	if _eventos.has("pantallazo_azul"):
		_eventos["pantallazo_azul"].call("configurar", pool)
	if _eventos.has("lluvia_popups"):
		_eventos["lluvia_popups"].call("configurar", self)
	if _eventos.has("sobrecarga"):
		_eventos["sobrecarga"].call("configurar", self)

func _ready() -> void:
	add_to_group("mundo")
	_rng.randomize() # valor por defecto; la partida lo siembra con sembrar()
	_construir_eventos()

## Crea los tres eventos guionizados como hijos (Node "Eventos"), con su
## clave de tabla y nombre propio (tools/check_project.gd los inspecciona).
func _construir_eventos() -> void:
	var contenedor := Node.new()
	contenedor.name = "Eventos"
	add_child(contenedor)
	_eventos = {
		"pantallazo_azul": load("res://scripts/events/pantallazo_azul.gd").new(),
		"lluvia_popups": load("res://scripts/events/lluvia_popups.gd").new(),
		"sobrecarga": load("res://scripts/events/sobrecarga.gd").new(),
	}
	for clave in _eventos:
		var evento: EventoBase = _eventos[clave]
		evento.clave = str(clave)
		evento.name = str(clave)
		contenedor.add_child(evento)

## Lo llama GameState.nueva_partida (grupo "mundo") con la semilla de la
## partida: stream propio del spawner, determinista en la simulación del check.
func sembrar(semilla: int) -> void:
	_rng.seed = semilla + 101

## Fija la StageData de la partida (llamado por main.gd al iniciar).
func establecer_etapa(nueva_etapa: StageData) -> void:
	etapa = nueva_etapa
	_acumulador = 0.0
	_miniboss_spawnados.clear()
	_jefe_spawnado = false
	# Eventos (T8): la programación es por etapa; nada debe heredarse.
	_eventos_pendientes.clear()
	_eventos_programados.clear()
	_ultimo_evento = -999.0
	for clave in _eventos:
		(_eventos[clave] as EventoBase).cancelar()

## Recuento de spawn por tipo (debug y tools/check_project.gd).
func tipos_spawnidos() -> Dictionary:
	return _tipos_spawnidos

func _process(delta: float) -> void:
	if _pool == null or _jugador == null or etapa == null or not GameState.jugando():
		return
	dificultad = GameState.dificultad()
	var minuto := int(GameState.tiempo / 60.0)
	var tramo: Dictionary = etapa.tramo_en(minuto)
	if tramo.is_empty():
		return
	_programar_especiales(minuto, tramo)
	_programar_eventos(tramo)
	_procesar_eventos()
	# Spawn continuo: intervalo del tramo (ajustado por infección y eventos)
	# y lotes del roster (pesos).
	_acumulador += delta
	var intervalo := maxf(0.05, float(tramo.get("intervalo_spawn", 1.0)))
	# Infección (S5): a más infección, spawns más rápidos (hasta +50 % a 100).
	intervalo /= 1.0 + GameState.infeccion / INFECCION_DIV_SPAWN
	# Eventos (S3): efectos guionizados que alteran el spawn (p. ej. el
	# Pantallazo azul lo reduce a la mitad mientras está activo).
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
func _elegir_entrada_roster(roster: Array) -> Dictionary:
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

## Miniboss del tramo y jefe de la etapa, programados por minuto absoluto.
func _programar_especiales(minuto: int, tramo: Dictionary) -> void:
	var mb = tramo.get("miniboss", null)
	if mb is Dictionary and not mb.is_empty():
		var tipo_mb := str(mb.get("tipo", ""))
		var mmin := float(mb.get("minuto", minuto))
		var clave := tipo_mb + "@" + str(mmin)
		if GameState.tiempo >= mmin * 60.0 and not _miniboss_spawnados.has(clave):
			_miniboss_spawnados[clave] = true
			spawn_miniboss(tipo_mb, maxi(1, int(mb.get("cantidad", 1))))
	var jefe: Dictionary = etapa.jefe
	if not jefe.is_empty() and not _jefe_spawnado:
		if GameState.tiempo >= float(jefe.get("minuto", 0.0)) * 60.0:
			_jefe_spawnado = true
			spawn_jefe()

# --- Eventos guionizados (T8, S3) ---------------------------------------------

## Programa los eventos del tramo activo (una vez por tramo): cada clave de
## `eventos` se dispara en un segundo aleatorio del tramo (determinista: usa
## el rng sembrado de la partida). Las claves desconocidas se ignoran con
## aviso (la tabla se valida en StageData.validar y tools/check_project.gd).
func _programar_eventos(tramo: Dictionary) -> void:
	var claves: Array = tramo.get("eventos", [])
	if claves.is_empty():
		return
	var mdesde := int(tramo.get("minuto_desde", 0))
	if _eventos_programados.has(mdesde):
		return
	_eventos_programados[mdesde] = true
	# Largo del tramo (hasta el siguiente o el fin de la etapa) para no
	# pasarse de su ventana.
	var limite := float(mdesde + 1) * 60.0
	if etapa != null:
		for t in etapa.tramos:
			if t is Dictionary and int(t.get("minuto_desde", 0)) > mdesde:
				limite = float(int(t.get("minuto_desde", 0))) * 60.0
				break
	var margen := clampf(limite - float(mdesde) * 60.0 - 8.0, EVENTO_OFFSET_MIN + 1.0, EVENTO_OFFSET_MAX)
	for clave in claves:
		if not _eventos.has(str(clave)):
			push_warning("spawner: evento desconocido en la tabla: " + str(clave))
			continue
		_eventos_pendientes.append({
			"clave": str(clave),
			"tiempo": float(mdesde) * 60.0 + _rng.randf_range(EVENTO_OFFSET_MIN, margen),
		})

## Dispara los eventos pendientes cuyo segundo llegó, con enfriamiento global
## (nunca dos eventos solapados) y subida de infección (+10 por evento).
func _procesar_eventos() -> void:
	if _eventos_pendientes.is_empty():
		return
	var ahora := GameState.tiempo
	for i in range(_eventos_pendientes.size() - 1, -1, -1):
		var p: Dictionary = _eventos_pendientes[i]
		if ahora < float(p["tiempo"]):
			continue
		var evento: EventoBase = _eventos[str(p["clave"])]
		if evento.activo or ahora - _ultimo_evento < EVENTO_ENFRIAMIENTO:
			p["tiempo"] = ahora + 5.0 # reintento más tarde (enfriamiento/solape)
			continue
		_eventos_pendientes.remove_at(i)
		_ultimo_evento = ahora
		GameState.sumar_infeccion(INFECCION_POR_EVENTO)
		evento_aviso.emit(str(p["clave"]))
		evento.iniciar(evento.duracion)

## Multiplicador de intervalo de spawn del evento activo (Pantallazo lo
## reduce a la mitad); 1.0 si no hay ningún evento activo.
func _modificador_spawn() -> float:
	for clave in _eventos:
		var evento: EventoBase = _eventos[clave]
		if evento.activo:
			return evento.modificador_spawn
	return 1.0

## Spawn para eventos guionizados (T8): `cantidad` unidades de `tipo`.
## Con `desde_arriba` caen sobre la cabeza del jugador (Lluvia de popups);
## si no, en el anillo normal de cámara. Devuelve cuántos spawnearon
## (el sub-pool puede estar agotado).
func spawn_por_evento(tipo: String, cantidad: int, desde_arriba := false) -> int:
	var hechos := 0
	for i in cantidad:
		var pos := Vector2.INF
		if desde_arriba and _jugador != null:
			pos = Vector2(
					_jugador.global_position.x + _rng.randf_range(-90.0, 90.0),
					_jugador.global_position.y - RADIO_SPAWN - 40.0 + _rng.randf_range(0.0, 50.0))
		if _spawnear(tipo, false, pos) != null:
			hechos += 1
	return hechos

## Un miniboss por tramo: `cantidad` élites del tipo (enjambre permitido).
func spawn_miniboss(tipo: String, cantidad: int) -> void:
	var primero: Node2D = null
	for i in cantidad:
		var n := _spawnear(tipo, true)
		if n == null:
			break
		if primero == null:
			primero = n
	if primero != null:
		miniboss_spawn.emit(primero)

## El jefe de la etapa (Kernel Corrupto en núcleo): instancia única por
## partida, en su minuto programado.
func spawn_jefe() -> void:
	var ruta := str(etapa.jefe.get("escena", ""))
	if ruta == "" or not ResourceLoader.exists(ruta):
		push_warning("spawner: escena de jefe inválida: " + ruta)
		return
	var jefe: Node2D = load(ruta).instantiate()
	# Contenedor: Enemigos de la partida si existe; si no, el padre del spawner.
	var contenedor: Node = get_parent().get_node_or_null("Enemigos")
	if contenedor == null:
		contenedor = get_parent()
	contenedor.add_child(jefe)
	var ang := _rng.randf() * TAU
	var pos := _jugador.global_position + Vector2.from_angle(ang) * (RADIO_SPAWN + 60.0)
	jefe.call("reset", pos, {"grid": _grid, "jugador": _jugador})
	jefe_spawn.emit(jefe)

## Un lote del roster del tramo: tipo por peso, cantidad_lote unidades.
func _spawn_lote_roster(tramo: Dictionary) -> void:
	var roster: Array = tramo.get("roster", [])
	if roster.is_empty():
		return
	var r: Dictionary = _elegir_entrada_roster(roster)
	if r.is_empty():
		return
	var lote := maxi(1, int(r.get("cantidad_lote", 1)))
	for i in lote:
		_spawnear(str(r.get("tipo", "")), bool(r.get("elite", false)))

## Rellena hasta densidad_min del tramo (una unidad por iteración, con tope
## por frame para evitar picos). En la simulación del check (sin muertes) la
## población sube hasta el mínimo del tramo activo.
func _rellenar_densidad(tramo: Dictionary) -> void:
	var minimo := int(float(tramo.get("densidad_min", 0.0)))
	var roster: Array = tramo.get("roster", [])
	var forzado := 0
	while _pool.activos < minimo and forzado < MAX_FORZADO_POR_FRAME:
		var r: Dictionary = _elegir_entrada_roster(roster)
		if r.is_empty() or _spawnear(str(r.get("tipo", "")), bool(r.get("elite", false))) == null:
			return
		forzado += 1

## Spawn con las ESTADISTICAS del tipo + multiplicadores de la etapa +
## progresión intra-etapa. `posicion` INF = anillo normal de cámara (los
## eventos pueden forzar la posición, p. ej. la lluvia desde arriba).
## Devuelve el nodo (o null si el sub-pool está agotado).
func _spawnear(tipo: String, elite: bool, posicion := Vector2.INF) -> Node2D:
	if _pool == null:
		return null
	var n: Node2D = _pool.pedir(tipo)
	if n == null:
		return null # sub-pool agotado: sin instantiate en caliente
	var est := _estadisticas_de(tipo)
	var factor_vida := lerpf(PROGRESION_VIDA[0], PROGRESION_VIDA[1], dificultad) * float(etapa.mult_vida)
	var factor_vel := lerpf(PROGRESION_VELOCIDAD[0], PROGRESION_VELOCIDAD[1], dificultad) * float(etapa.mult_velocidad)
	var factor_dano := lerpf(PROGRESION_DANO[0], PROGRESION_DANO[1], dificultad) * float(etapa.mult_dano)
	var pos := _posicion_spawn() if posicion == Vector2.INF else posicion
	n.call("reset", pos, {
		"vida": float(est.get("vida", 20.0)) * factor_vida,
		"velocidad": float(est.get("velocidad", 40.0)) * factor_vel,
		"dano_contacto": float(est.get("dano_contacto", DANO_CONTACTO_DEFECTO)) * factor_dano,
		"grid": _grid,
		"jugador": _jugador,
		"pool": _pool_de(tipo),
		"elite": elite,
	})
	_conectar_recompensas(n, tipo, elite)
	_tipos_spawnidos[tipo] = int(_tipos_spawnidos.get(tipo, 0)) + 1
	return n

## Sub-pool concreto del tipo (el enemigo se devuelve a él al morir).
func _pool_de(tipo: String) -> PoolNodos:
	for tipo_pool in _pool.tipos():
		if str(tipo_pool) == tipo:
			return _pool.get_node_or_null("Pool_" + str(tipo)) as PoolNodos
	return null

## Recompensas de cripto-bits: el Ransomware suelta bonus al morir (señal
## propia de T6) y cualquier élite common cuenta al morir (señal muerta).
## Conexiones persistentes (los nodos del pool se reutilizan): una sola vez.
func _conectar_recompensas(n: Node2D, tipo: String, elite: bool) -> void:
	if tipo == "ransomware" and n.has_signal("bonus_soltado") \
			and not n.is_connected("bonus_soltado", _on_bonus_ransomware):
		n.connect("bonus_soltado", _on_bonus_ransomware)
	if elite and not n.is_connected("muerta", _on_muerta_elite):
		n.connect("muerta", _on_muerta_elite)

func _on_bonus_ransomware(_posicion: Vector2) -> void:
	cripto_ganado.emit(CRIPTO_RANSOMWARE)

func _on_muerta_elite(_tipo: String, _posicion: Vector2, es_elite: bool) -> void:
	if es_elite:
		cripto_ganado.emit(CRIPTO_ELITE)
		# Infección (T8, S5): cada élite que muere libera corrupción (+6).
		GameState.sumar_infeccion(INFECCION_POR_MUERTA_ELITE)

## Estadísticas base del tipo (constante ESTADISTICAS de su script).
func _estadisticas_de(tipo: String) -> Dictionary:
	if _estadisticas.has(tipo):
		return _estadisticas[tipo]
	var ruta := "res://scenes/gusano.tscn" if tipo == "gusano" else "res://scenes/enemies/%s.tscn" % tipo
	var est: Dictionary = {}
	if ResourceLoader.exists(ruta):
		var escena = load(ruta)
		var script = escena.get_script() if escena != null else null
		if script != null:
			est = script.get_script_constant_map().get("ESTADISTICAS", {})
	_estadisticas[tipo] = est
	return est

## Posición fuera de la cámara, alrededor del jugador.
func _posicion_spawn() -> Vector2:
	var ang := _rng.randf() * TAU
	var radio := RADIO_SPAWN + _rng.randf_range(0.0, 50.0)
	return _jugador.global_position + Vector2.from_angle(ang) * radio