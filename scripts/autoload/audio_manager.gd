extends Node
## Audio manager: buses, saved volumes, SFX with variants/pitch,
## priority voice pool, layered music with crossfade and ducking.
##
## Naming convention (folders under res://assets/audio/):
##   sfx/<name>_<n>.ogg|wav   -> play_sfx("<name>")  (n = variant 1..N)
##   ui/<name>_<n>.ogg|wav    -> play_sfx("<name>")  (UI bus)
##   music/capa_1..3, menu      -> game / menu music
## Missing files are ignored without error.

signal unlocked

const BUSES: Array[String] = ["Música", "SFX", "UI"] # in addition to Master
const MAX_VOCES := 12
const EXTENSIONES: Array[String] = ["ogg", "wav"]
const CAPAS: Array[String] = ["capa_1", "capa_2", "capa_3"]

## name -> {"streams": Array[AudioStream], "bus": String}
var _catalogo: Dictionary = {}
var _voces: Array[AudioStreamPlayer] = []
var _prioridad: Array[int] = []
var _inicio_voz: Array[int] = [] # start ms, to steal the oldest voice
var _musica: Dictionary = {} # name -> AudioStreamPlayer
var _modo_musica := "" # "", "menu" or "game"
var _capas_activas: Array[bool] = [true, false, false]
var _duck_db := 0.0
var _duck_tween: Tween
var _desbloqueado := true
var _pendiente_musica := ""
## In headless the audio driver is simulated: nobody listens and active
## playbacks are reported as leaks when the process exits.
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
	# On web the browser requires a user gesture before playing audio.
	_desbloqueado = not Platform.is_web()
	# Note: OS.has_feature("headless") is false; the display server does report it.
	_headless = DisplayServer.get_name() == "headless"

# --- Buses and volumes --------------------------------------------------------

## Creates any missing buses (there is no default layout).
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
		db += _duck_db # ducking adds to the user volume
	AudioServer.set_bus_volume_db(idx, db)

# --- SFX ---------------------------------------------------------------------

func _escanear(carpeta: String, bus: String) -> void:
	var dir := DirAccess.open("res://assets/audio/" + carpeta)
	if dir == null:
		return
	for f in dir.get_files():
		# In exported builds they appear as x.ogg.import / x.ogg.remap.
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

## Plays an SFX with a random variant and pitch variation.
## Higher priority = more important. tono_base multiplies the pitch (the
## byte chain uses it to raise pitch). Returns false when it does not play
## (missing, muted for lack of voices, or audio locked on web).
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

## Free voice; if none, steals the lowest-priority one (the oldest on tie)
## as long as it is not more important than the incoming one.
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

# --- Music -------------------------------------------------------------------

## Menu music, with crossfade from whatever is playing.
func play_menu_music(duracion := 1.0) -> void:
	_cambiar_musica("menu", duracion)

## Run music: layer_1 always, layer_2/3 per set_layer_active().
func play_game_music(duracion := 1.0) -> void:
	_cambiar_musica("juego", duracion)

func _cambiar_musica(modo: String, duracion: float) -> void:
	if _headless:
		return # no real sound output; avoids playbacks hanging on exit
	if not _desbloqueado:
		_pendiente_musica = modo # starts after the first gesture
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
			mp.play() # all layers start at once to stay synchronized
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

## Activates/deactivates a layer (0..2) during the run with a fade.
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

## Ducks the music during an event and restores it afterwards.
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

# --- Web unlock --------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if _desbloqueado:
		return
	if (event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey) and event.is_pressed():
		_desbloqueado = true
		unlocked.emit()
		if _pendiente_musica != "":
			_cambiar_musica(_pendiente_musica, 1.0)

## On tree exit all audio is stopped: players active when the process ends
## leave "playbacks" and streams hanging in the audio server
## (leaks reported at close).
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
