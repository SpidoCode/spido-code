extends Node

const BUS_MUSICA := "Musica"
const BUS_EFECTOS := "Efectos"
const MAX_EFECTOS_ACTIVOS := 16
const COOLDOWN_HOVER_MSEC := 50
const VOLUMEN_MUSICA_MUNDO_DB := -17.0
const VOLUMEN_MUSICA_MENU_DB := -20.0

const RUTAS_SONIDOS := {
	"musica_asteroide": "res://sonidos/musica/ambiente_asteroide.wav",
	"musica_menu": "res://sonidos/musica/ambiente_menu.wav",
	"paso_servo": "res://sonidos/spid/movimiento/paso_servo.wav",
	"giro_servo": "res://sonidos/spid/movimiento/giro_servo.wav",
	"taladro_pulso": "res://sonidos/spid/minado/taladro_pulso.wav",
	"rotura_verde": "res://sonidos/spid/minado/rotura_verde.wav",
	"rotura_morado": "res://sonidos/spid/minado/rotura_morado.wav",
	"rotura_azul": "res://sonidos/spid/minado/rotura_azul.wav",
	"transferencia_inicio": "res://sonidos/spid/acciones/transferencia_inicio.wav",
	"transferencia_fin": "res://sonidos/spid/acciones/transferencia_fin.wav",
	"reset_base": "res://sonidos/spid/acciones/reset_base.wav",
	"choque_borde": "res://sonidos/spid/errores/choque_borde.wav",
	"taladro_bloqueado": "res://sonidos/spid/errores/taladro_bloqueado.wav",
	"ui_click": "res://sonidos/ui/click.wav",
	"ui_hover": "res://sonidos/ui/hover.wav",
	"ui_compra": "res://sonidos/ui/compra_mejora.wav",
	"ui_mision": "res://sonidos/ui/mision_completada.wav",
	"ui_ejecutar": "res://sonidos/ui/codigo_ejecutar.wav",
	"ui_error": "res://sonidos/ui/error_codigo.wav",
}

var _streams: Dictionary = {}
var _ambient_player: AudioStreamPlayer
var _musica_actual: String = ""
var _tween_musica: Tween
var _connected_buttons: Dictionary = {}
var _reproductores_activos: Array[AudioStreamPlayer] = []
var _ultimo_hover_msec: int = 0


func _ready() -> void:
	_configurar_buses()
	_precargar_sonidos()

	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.name = "AmbienteEspacial"
	_ambient_player.volume_db = -36.0
	_ambient_player.bus = BUS_MUSICA
	add_child(_ambient_player)

	get_tree().node_added.connect(_on_node_added)
	_conectar_botones(get_tree().root)
	_actualizar_ambiente()
	get_tree().scene_changed.connect(_actualizar_ambiente)


func _configurar_buses() -> void:
	if AudioServer.get_bus_index(BUS_MUSICA) == -1:
		AudioServer.add_bus()
		var idx := AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(idx, BUS_MUSICA)
		AudioServer.set_bus_send(idx, "Master")

	if AudioServer.get_bus_index(BUS_EFECTOS) == -1:
		AudioServer.add_bus()
		var idx := AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(idx, BUS_EFECTOS)
		AudioServer.set_bus_send(idx, "Master")


func _precargar_sonidos() -> void:
	for clave in RUTAS_SONIDOS.keys():
		var ruta: String = RUTAS_SONIDOS[clave]
		var stream := _cargar_stream(ruta, clave.begins_with("musica_"))
		if stream != null:
			_streams[clave] = stream


func _cargar_stream(ruta: String, es_loop: bool) -> AudioStream:
	var stream: AudioStream = null
	if ResourceLoader.exists(ruta):
		stream = ResourceLoader.load(ruta) as AudioStream
	if stream == null and FileAccess.file_exists(ruta):
		stream = AudioStreamWAV.load_from_file(ruta)
	if stream is AudioStreamWAV and es_loop:
		var wav := stream as AudioStreamWAV
		if wav.loop_mode == AudioStreamWAV.LOOP_DISABLED and wav.data.size() > 0:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = wav.data.size() >> (2 if wav.stereo else 1)
	return stream


func obtener_stream(clave: String) -> AudioStream:
	if _streams.has(clave):
		return _streams[clave] as AudioStream
	if RUTAS_SONIDOS.has(clave):
		var s := _cargar_stream(RUTAS_SONIDOS[clave], clave.begins_with("musica_"))
		if s != null:
			_streams[clave] = s
		return s
	return null


func _on_node_added(node: Node) -> void:
	if node is Button:
		_conectar_boton(node)


func _conectar_botones(node: Node) -> void:
	if node is Button:
		_conectar_boton(node)
	for child in node.get_children():
		_conectar_botones(child)


func _conectar_boton(boton: Button) -> void:
	if _connected_buttons.has(boton):
		return
	_connected_buttons[boton] = true
	boton.tree_exiting.connect(func(): _connected_buttons.erase(boton))
	boton.pressed.connect(_on_boton_pressed.bind(boton))
	boton.mouse_entered.connect(_on_boton_hover.bind(boton))


func _on_boton_pressed(boton: Button) -> void:
	if is_instance_valid(boton) and boton.disabled:
		return
	_reproducir_efecto("ui_click", -8.0, 0.97, 1.03)


func _on_boton_hover(boton: Button) -> void:
	if is_instance_valid(boton) and boton.disabled:
		return
	var ahora := Time.get_ticks_msec()
	if ahora - _ultimo_hover_msec < COOLDOWN_HOVER_MSEC:
		return
	_ultimo_hover_msec = ahora
	_reproducir_efecto("ui_hover", -17.0, 0.96, 1.05)


func _reproducir_efecto(
	clave: String,
	volumen_db: float = -6.0,
	pitch_min: float = 1.0,
	pitch_max: float = 1.0
) -> void:
	var sonido := obtener_stream(clave)
	if sonido == null or not is_inside_tree():
		return

	# Limita jugadores concurrentes para evitar saturación en bucles rápidos
	while _reproductores_activos.size() >= MAX_EFECTOS_ACTIVOS:
		var antiguo: AudioStreamPlayer = _reproductores_activos.pop_front()
		if is_instance_valid(antiguo):
			antiguo.stop()
			antiguo.queue_free()

	var player := AudioStreamPlayer.new()
	player.stream = sonido
	player.volume_db = volumen_db
	player.pitch_scale = pitch_min if is_equal_approx(pitch_min, pitch_max) else randf_range(pitch_min, pitch_max)
	player.bus = BUS_EFECTOS
	add_child(player)
	_reproductores_activos.append(player)
	player.finished.connect(func():
		_reproductores_activos.erase(player)
		if is_instance_valid(player):
			player.queue_free()
	)
	player.play()


func _actualizar_ambiente() -> void:
	if _ambient_player == null or not is_inside_tree():
		return
	var escena := get_tree().current_scene
	var clave_deseada := ""
	var volumen_objetivo := VOLUMEN_MUSICA_MUNDO_DB
	if escena != null:
		if escena.name == "Mundo":
			clave_deseada = "musica_asteroide"
			volumen_objetivo = VOLUMEN_MUSICA_MUNDO_DB
		elif escena.name in ["MenuInicio", "Auth", "Perfil"]:
			clave_deseada = "musica_menu"
			volumen_objetivo = VOLUMEN_MUSICA_MENU_DB

	if clave_deseada.is_empty():
		if _ambient_player.playing:
			_fade_musica_y_detener()
		_musica_actual = ""
		return

	if _musica_actual == clave_deseada and _ambient_player.playing:
		return

	var stream := obtener_stream(clave_deseada)
	if stream == null:
		return
	_musica_actual = clave_deseada
	if _tween_musica != null and _tween_musica.is_valid():
		_tween_musica.kill()
	_ambient_player.stream = stream
	_ambient_player.volume_db = -36.0
	_ambient_player.play()
	_tween_musica = create_tween()
	_tween_musica.tween_property(_ambient_player, "volume_db", volumen_objetivo, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _fade_musica_y_detener() -> void:
	if _tween_musica != null and _tween_musica.is_valid():
		_tween_musica.kill()
	_tween_musica = create_tween()
	_tween_musica.tween_property(_ambient_player, "volume_db", -40.0, 0.45)
	_tween_musica.tween_callback(func():
		if is_instance_valid(_ambient_player):
			_ambient_player.stop()
	)


# --- API PÚBLICA DE AUDIO PARA SPID Y GAMEPLAY ---

func reproducir_paso_spid(tiempo_paso: float = 0.4) -> void:
	var factor_vel := clampf(0.4 / maxf(tiempo_paso, 0.08), 0.85, 1.35)
	_reproducir_efecto("paso_servo", -11.0, 0.92 * factor_vel, 1.06 * factor_vel)


func reproducir_giro_spid() -> void:
	_reproducir_efecto("giro_servo", -13.0, 0.95, 1.08)


func reproducir_pulso_taladro(progreso: float = 0.0) -> void:
	var pitch_base := lerpf(0.94, 1.24, clampf(progreso, 0.0, 1.0))
	_reproducir_efecto("taladro_pulso", -10.5, pitch_base - 0.03, pitch_base + 0.03)


func reproducir_rotura_mineral(tipo_mineral: String = "verde") -> void:
	match tipo_mineral.strip_edges().to_lower():
		"azul":
			_reproducir_efecto("rotura_azul", -5.5, 0.98, 1.04)
		"morado":
			_reproducir_efecto("rotura_morado", -6.5, 0.97, 1.04)
		_:
			_reproducir_efecto("rotura_verde", -7.0, 0.96, 1.05)


func reproducir_transferencia_inicio() -> void:
	_reproducir_efecto("transferencia_inicio", -7.5, 0.98, 1.03)


func reproducir_transferencia_fin() -> void:
	_reproducir_efecto("transferencia_fin", -7.0, 0.99, 1.02)


func reproducir_reset_base() -> void:
	_reproducir_efecto("reset_base", -8.5, 0.97, 1.03)


func reproducir_choque_borde() -> void:
	_reproducir_efecto("choque_borde", -6.5, 0.94, 1.04)


func reproducir_taladro_bloqueado() -> void:
	_reproducir_efecto("taladro_bloqueado", -6.5, 0.95, 1.05)


func reproducir_compra_mejora() -> void:
	_reproducir_efecto("ui_compra", -6.5, 0.98, 1.03)


func reproducir_mision_completada() -> void:
	_reproducir_efecto("ui_mision", -6.0, 1.0, 1.0)


func reproducir_codigo_ejecutar() -> void:
	_reproducir_efecto("ui_ejecutar", -9.5, 0.98, 1.03)


func reproducir_error_codigo() -> void:
	_reproducir_efecto("ui_error", -7.5, 0.98, 1.02)


func reproducir_preview_efectos() -> void:
	_reproducir_efecto("rotura_verde", -8.0, 1.0, 1.0)
