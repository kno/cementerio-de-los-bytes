extends Node
## Gestor de audio: buses, volúmenes guardados, SFX con variantes/pitch,
## pool de voces con prioridad, música por capas con crossfade y ducking.
##
## Convención de names (carpetas en res://assets/audio/):
##   sfx/<name>_<n>.ogg|wav   -> play_sfx("<name>")  (n = variante 1..N)
##   ui/<name>_<n>.ogg|wav    -> play_sfx("<name>")  (bus UI)
##   music/capa_1..3, menu      -> música del juego / menú
## Los archivos ausentes se ignoran sin error.

signal unlocked

const BUSES: Array[String] = ["Música", "SFX", "UI"] # además de Master
const MAX_VOCES := 12
const EXTENSIONES: Array[String] = ["ogg", "wav"]
const CAPAS: Array[String] = ["capa_1", "capa_2", "capa_3"]

## name -> {"streams": Array[AudioStream], "bus": String}
var _catalogo: Dictionary = {}
var _voces: Array[AudioStreamPlayer] = []
var _prioridad: Array[int] = []
var _inicio_voz: Array[int] = [] # ms de arranque, para robar la más antigua
var _musica: Dictionary = {} # name -> AudioStreamPlayer
var _modo_musica := "" # "", "menu" o "juego"
var _capas_activas: Array[bool] = [true, false, false]
var _duck_db := 0.0
var _duck_tween: Tween
var _desbloqueado := true
var _pendiente_musica := ""
## En headless el driver de audio es simulado: no hay nadie que oiga y los
## playbacks active se reportan como fugas al terminar el proceso.
var _headless := false
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_crear_buses()
	_apply_volumenes_guardados()
	_escanear("sfx", "SFX")
	_escanear("ui", "UI")
	for i in MAX_VOCES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_voces.append(p)
		_prioridad.append(0)
		_inicio_voz.append(0)
	for n in CAPAS + ["menu"]:
		var mp := AudioStreamPlayer.new()
		mp.bus = "Música"
		mp.volume_db = -80.0
		mp.stream = _cargar("music", n)
		add_child(mp)
		_musica[n] = mp
	# En web el navegador exige un gesto del usuario antes de reproducir audio.
	_desbloqueado = not Platform.is_web()
	# Nota: OS.has_feature("headless") da false; el servidor de pantalla sí lo indica.
	_headless = DisplayServer.get_name() == "headless"

# --- Buses y volúmenes -------------------------------------------------------

## Crea los buses que falten (no hay layout por defecto).
func _crear_buses() -> void:
	for b in BUSES:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, b)
			AudioServer.set_bus_send(idx, "Master")

func _apply_volumenes_guardados() -> void:
	for b in ["Master"] + BUSES:
		set_volume(b, SaveManager.get_volume(b), false)

## Volumen lineal 0..1 por bus; optionalmente lo guarda en disco.
func set_volume(bus: String, lineal: float, guardar := true) -> void:
	SaveManager.set_volume(bus, lineal)
	_apply_bus(bus)
	if guardar:
		SaveManager.save_data()

func get_volume(bus: String) -> float:
	return SaveManager.get_volume(bus)

func _apply_bus(bus: String) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx == -1:
		return
	var db := linear_to_db(maxf(SaveManager.get_volume(bus), 0.0001))
	if bus == "Música":
		db += _duck_db # el ducking se suma al volumen del usuario
	AudioServer.set_bus_volume_db(idx, db)

# --- SFX ---------------------------------------------------------------------

func _escanear(carpeta: String, bus: String) -> void:
	var dir := DirAccess.open("res://assets/audio/" + carpeta)
	if dir == null:
		return
	for f in dir.get_files():
		# En builds exportadas aparecen como x.ogg.import / x.ogg.remap.
		var name := f.trim_suffix(".import").trim_suffix(".remap")
		if name.get_extension() not in EXTENSIONES:
			continue
		var base := name.get_basename()
		var grupo := base
		var sep := base.rfind("_")
		if sep > 0 and base.substr(sep + 1).is_valid_int():
			grupo = base.substr(0, sep)
		var s := load("res://assets/audio/%s/%s" % [carpeta, name]) as AudioStream
		if s == null:
			continue
		if not _catalogo.has(grupo):
			_catalogo[grupo] = {"streams": [], "bus": bus}
		_catalogo[grupo]["streams"].append(s)

func _cargar(carpeta: String, name: String) -> AudioStream:
	for ext in EXTENSIONES:
		var path := "res://assets/audio/%s/%s.%s" % [carpeta, name, ext]
		if ResourceLoader.exists(path):
			var s := load(path) as AudioStream
			_activar_bucle(s)
			return s
	return null

func _activar_bucle(s: AudioStream) -> void:
	if s is AudioStreamOggVorbis:
		s.loop = true
	elif s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		var bytes_muestra := 2 if s.format == AudioStreamWAV.FORMAT_16_BITS else 1
		s.loop_end = s.data.size() / (bytes_muestra * (2 if s.stereo else 1))

func has_sfx(name: String) -> bool:
	return _catalogo.has(name)

## Reproduce un SFX con variante aleatoria y variación de tono.
## prioridad mayor = más importante. tono_base multiplica el tono (el
## encadenado de bytes lo usa para raise el pitch). Devuelve false si no suena
## (inexistente, silenciado por falta de voces o audio bloqueado en web).
func play_sfx(name: String, prioridad := 1, variacion_pitch := 0.08, volumen_db := 0.0, tono_base := 1.0) -> bool:
	if _headless or not _desbloqueado or not _catalogo.has(name):
		return false
	var voz := _buscar_voz(prioridad)
	if voz == -1:
		return false
	var entrada: Dictionary = _catalogo[name]
	var p := _voces[voz]
	p.stop()
	p.stream = entrada["streams"][_rng.randi() % entrada["streams"].size()]
	p.bus = entrada["bus"]
	p.pitch_scale = tono_base * (1.0 + _rng.randf_range(-variacion_pitch, variacion_pitch))
	p.volume_db = volumen_db
	p.play()
	_prioridad[voz] = prioridad
	_inicio_voz[voz] = Time.get_ticks_msec()
	return true

## Voz libre; si no hay, roba la de menor prioridad (la más antigua en empate)
## siempre que no sea más importante que la entrante.
func _buscar_voz(prioridad: int) -> int:
	var robar := -1
	for i in MAX_VOCES:
		if not _voces[i].playing:
			return i
		if _prioridad[i] <= prioridad:
			if robar == -1 or _prioridad[i] < _prioridad[robar] \
					or (_prioridad[i] == _prioridad[robar] and _inicio_voz[i] < _inicio_voz[robar]):
				robar = i
	return robar

# --- Música ------------------------------------------------------------------

## Música del menú, con crossfade desde lo que suene.
func play_menu_music(duracion := 1.0) -> void:
	_cambiar_musica("menu", duracion)

## Música de run: capa_1 siempre, capa_2/3 según set_layer_active().
func play_game_music(duracion := 1.0) -> void:
	_cambiar_musica("juego", duracion)

func _cambiar_musica(modo: String, duracion: float) -> void:
	if _headless:
		return # sin salida de sonido real; evita playbacks colgados al salir
	if not _desbloqueado:
		_pendiente_musica = modo # se iniciará tras el primer gesto
		return
	_modo_musica = modo
	_pendiente_musica = ""
	for n in _musica:
		var mp: AudioStreamPlayer = _musica[n]
		if mp.stream == null:
			continue
		var objetivo := _volumen_objetivo(n)
		if objetivo > -80.0 and not mp.playing:
			mp.volume_db = -80.0
			mp.play() # all las capas arrancan a la vez para quedar sincronizadas
		_fundir(mp, objetivo, duracion)

func _volumen_objetivo(name: String) -> float:
	if _modo_musica == "menu":
		return 0.0 if name == "menu" else -80.0
	if _modo_musica == "juego" and name != "menu":
		return 0.0 if _capas_activas[CAPAS.find(name)] else -80.0
	return -80.0

func _fundir(mp: AudioStreamPlayer, db: float, duracion: float) -> void:
	var t := create_tween()
	t.tween_property(mp, "volume_db", db, duracion)
	if db <= -80.0:
		t.tween_callback(func(): if mp.volume_db <= -79.0: mp.stop())

## Activa/desactiva una capa (0..2) durante la run con fundido.
func set_layer_active(capa: int, activa: bool, duracion := 2.0) -> void:
	if capa < 0 or capa >= CAPAS.size():
		return
	_capas_activas[capa] = activa
	if _modo_musica == "juego":
		var mp: AudioStreamPlayer = _musica[CAPAS[capa]]
		if mp.stream:
			if activa and not mp.playing:
				mp.play(_musica[CAPAS[0]].get_playback_position() if _musica[CAPAS[0]].playing else 0.0)
			_fundir(mp, _volumen_objetivo(CAPAS[capa]), duracion)

func stop_music(duracion := 1.0) -> void:
	_modo_musica = ""
	_pendiente_musica = ""
	for n in _musica:
		_fundir(_musica[n], -80.0, duracion)

## Baja la música (ducking) durante un event y la devuelve después.
func duck(db := -10.0, entrada := 0.1, mantener := 0.4, salida := 0.6) -> void:
	if _duck_tween and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_tween = create_tween()
	_duck_tween.tween_method(_set_duck, _duck_db, db, entrada)
	_duck_tween.tween_interval(mantener)
	_duck_tween.tween_method(_set_duck, db, 0.0, salida)

func _set_duck(valor: float) -> void:
	_duck_db = valor
	_apply_bus("Música")

# --- Desbloqueo web ----------------------------------------------------------

func _input(event: InputEvent) -> void:
	if _desbloqueado:
		return
	if (event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey) and event.is_pressed():
		_desbloqueado = true
		unlocked.emit()
		if _pendiente_musica != "":
			_cambiar_musica(_pendiente_musica, 1.0)

## Al salir del árbol se dehas todo el audio: los reproductores active al
## terminar el proceso dejan "playbacks" y streams colgados en el servidor
## de audio (fugas reportadas al close).
func _exit_tree() -> void:
	if _duck_tween and _duck_tween.is_valid():
		_duck_tween.kill()
	for p in _voces:
		p.stop()
		p.stream = null
	for n in _musica:
		var mp: AudioStreamPlayer = _musica[n]
		mp.stop()
		mp.stream = null
