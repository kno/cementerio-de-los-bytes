extends CanvasLayer
## HUD: vida, XP, barra de escaneo (0-100 % en 15 min), contador de bajas,
## (Fase 2) iconos de armas y pasivos con su nivel y (T8/S5) el medidor de
## Nivel de infección con su icono. Todos los textos vía tr() y dentro de las
## zonas seguras (notch).

var _barra_vida: ProgressBar
var _barra_xp: ProgressBar
var _barra_escaneo: ProgressBar
var _barra_infeccion: ProgressBar
var _etiqueta_escaneo: Label
var _etiqueta_nivel: Label
var _etiqueta_bajas: Label
var _etiqueta_resultado: Label
var _aviso: Label
var _fila_armas: HBoxContainer
var _fila_pasivos: HBoxContainer
var _fila_boss: HBoxContainer
var _etiqueta_boss: Label
var _barra_boss: ProgressBar
var _jugador: Node2D
var _arsenal: Node
var _aviso_t := 0.0
## Jefe/miniboss activo (barra superior): nodo + si se actualiza por señal.
var _boss_nodo: Node = null
var _boss_por_senal := false
## Aviso de infección alta (S5): sfx una vez al cruzar el umbral (histéresis
## en 60 para no repetirlo mientras baja y sube).
var _infeccion_alertada := false

func _ready() -> void:
	_barra_vida = %BarraVida
	_barra_xp = %BarraXP
	_barra_escaneo = %BarraEscaneo
	_barra_infeccion = %BarraInfeccion
	_etiqueta_escaneo = %EtiquetaEscaneo
	_etiqueta_nivel = %EtiquetaNivel
	_etiqueta_bajas = %EtiquetaBajas
	_etiqueta_resultado = %Resultado
	_aviso = %Aviso
	_fila_armas = %FilaArmas
	_fila_pasivos = %FilaPasivos
	_fila_boss = %FilaBoss
	_etiqueta_boss = %EtiquetaBoss
	_barra_boss = %BarraBoss
	for barra: ProgressBar in [_barra_vida, _barra_xp, _barra_escaneo, _barra_boss, _barra_infeccion]:
		barra.max_value = 100.0
		barra.show_percentage = false
	_etiqueta_resultado.visible = false
	_aviso.visible = false
	# HUD dentro de zonas seguras (márgenes de notch/barras).
	UIManager.apply_safe_area($Margen)
	_jugador = get_tree().get_first_node_in_group("jugador")
	GameState.level_up.connect(_on_level_up)
	# El HUD solo existe durante la partida (JUGANDO/PAUSA); se oculta en
	# MENÚ/FIN para que sus barras no se dibujen encima de los menús.
	GameState.state_changed.connect(_on_state_changed)
	_aplicar_visibilidad_por_estado()
	_conectar_arsenal()

## Visibilidad por estado: el HUD solo se ve durante la partida. En MENÚ,
## selección de etapa y resultados queda oculto (bugfix pantalla de inicio
## web: sus barras se superponían a los textos del menú). Con el panel de
## nivel abierto (PAUSA) el HUD sigue visible debajo del panel.
func _on_state_changed(_nuevo: int) -> void:
	_aplicar_visibilidad_por_estado()

func _aplicar_visibilidad_por_estado() -> void:
	visible = GameState.hud_debe_verse()

func _conectar_arsenal() -> void:
	_arsenal = get_tree().get_first_node_in_group("arsenal")
	if _arsenal != null:
		_arsenal.arsenal_cambiado.connect(_refrescar_equipamiento)
		_refrescar_equipamiento()

## Rehace las filas de iconos de armas y pasivos (sólo al cambiar el arsenal).
func _refrescar_equipamiento() -> void:
	if _arsenal == null or _fila_armas == null:
		return
	for h in _fila_armas.get_children():
		h.queue_free()
	for h in _fila_pasivos.get_children():
		h.queue_free()
	for a in _arsenal.armas:
		_fila_armas.add_child(_icono_equipamiento(str(a.data.icono), int(a.nivel)))
	for p in _arsenal.pasivos:
		_fila_pasivos.add_child(_icono_equipamiento(str(p.data.icono), int(p.nivel)))

func _icono_equipamiento(ruta_icono: String, nivel: int) -> Control:
	var caja := HBoxContainer.new()
	caja.add_theme_constant_override("separation", 1)
	var icono := TextureRect.new()
	icono.custom_minimum_size = Vector2(12, 12)
	icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ruta_icono != "" and ResourceLoader.exists(ruta_icono):
		icono.texture = load(ruta_icono)
	caja.add_child(icono)
	var etiqueta := Label.new()
	etiqueta.text = str(nivel)
	etiqueta.add_theme_font_size_override("font_size", 8)
	caja.add_child(etiqueta)
	return caja
func _on_level_up(_nivel: int) -> void:
	AudioManager.play_sfx("level_up", 5)
	_aviso.text = tr("LEVEL_UP")
	_aviso.visible = true
	_aviso_t = 1.6
	UIManager.vibrate(80)

func _process(delta: float) -> void:
	if _arsenal == null:
		_conectar_arsenal() # el arsenal puede unirse al grupo después del HUD
	if _aviso_t > 0.0:
		_aviso_t -= delta
		if _aviso_t <= 0.0:
			_aviso.visible = false
	if _boss_nodo != null and not is_instance_valid(_boss_nodo):
		ocultar_boss() # el nodo murió y fue liberado por fuera
	elif _boss_nodo != null and not _boss_por_senal:
		# Miniboss sin señal vida_cambiada: seguimiento por sondeo.
		_actualizar_boss(float(_boss_nodo.get("vida")) / maxf(1.0, float(_boss_nodo.get("vida_max"))) * 100.0)
	if _jugador == null or not is_instance_valid(_jugador):
		_jugador = get_tree().get_first_node_in_group("jugador")
	if _jugador != null:
		_barra_vida.value = _jugador.vida / _jugador.vida_max * 100.0
	_barra_xp.value = float(GameState.xp) / float(maxi(1, GameState.xp_necesaria())) * 100.0
	_barra_escaneo.value = GameState.progreso_escaneo() * 100.0
	_etiqueta_escaneo.text = "%d%%" % int(round(GameState.progreso_escaneo() * 100.0))
	_etiqueta_nivel.text = "%s %d" % [tr("HUD_LEVEL"), GameState.nivel]
	_etiqueta_bajas.text = "%d" % GameState.bajas
	# Nivel de infección (T8, S5): barra propia + color por tramo (además de
	# la longitud, legible sin depender solo del color).
	_barra_infeccion.value = GameState.infeccion
	_barra_infeccion.modulate = _color_infeccion(GameState.infeccion)
	if GameState.infeccion >= 70.0 and not _infeccion_alertada:
		_infeccion_alertada = true
		AudioManager.play_sfx("infeccion", 4)
	elif GameState.infeccion < 60.0:
		_infeccion_alertada = false

## Color de la barra de infección según el nivel (paleta fija).
func _color_infeccion(valor: float) -> Color:
	var palette: Palette = GameState.PALETTE
	if valor >= 70.0:
		return palette.rojo
	if valor >= 40.0:
		return palette.amarillo
	return palette.verde

## Aviso de evento guionizado (T8, S3): subtítulo accesible reutilizando la
## etiqueta Aviso del HUD (la misma de "¡Subida de nivel!").
func mostrar_aviso_evento(clave: String) -> void:
	_aviso.text = tr("EVENTO_" + str(clave).to_upper())
	_aviso.visible = true
	_aviso_t = 3.0

## Barra de jefe/miniboss (T7, S8): `nombre` ya viene traducido; el rótulo de
## élite se antepone si el nodo es élite. El jefe Kernel Corrupto actualiza
## por su señal vida_cambiada; los minibosses, por sondeo en _process.
func mostrar_boss(nombre: String, nodo: Node) -> void:
	if nodo == null:
		return
	_boss_nodo = nodo
	_boss_por_senal = nodo.has_signal("vida_cambiada")
	var prefijo := tr("ENEMIGO_ELITE") + " · " if bool(nodo.get("es_elite")) else ""
	_etiqueta_boss.text = prefijo + nombre
	_fila_boss.visible = true
	if _boss_por_senal:
		if not nodo.is_connected("vida_cambiada", _on_boss_vida):
			nodo.connect("vida_cambiada", _on_boss_vida)
		_actualizar_boss(float(nodo.get("vida")) / maxf(1.0, float(nodo.get("vida_max"))) * 100.0)
	else:
		_actualizar_boss(100.0)

func ocultar_boss() -> void:
	_boss_nodo = null
	_boss_por_senal = false
	_fila_boss.visible = false

func _on_boss_vida(vida: float, vida_max: float) -> void:
	_actualizar_boss(vida / maxf(1.0, vida_max) * 100.0)

func _actualizar_boss(por_ciento: float) -> void:
	_barra_boss.value = clampf(por_ciento, 0.0, 100.0)

## Resultado básico: mensaje central (la pantalla completa es fase 3).
func mostrar_resultado(gano: bool) -> void:
	var palette: Palette = GameState.PALETTE
	_etiqueta_resultado.text = tr("RESULT_WIN") if gano else tr("GAME_OVER")
	_etiqueta_resultado.add_theme_color_override("font_color", palette.verde if gano else palette.rojo)
	_etiqueta_resultado.visible = true