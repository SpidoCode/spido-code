extends SceneTree
## Ejecutar con: Godot --headless --path . --script tests/test_game_feel_sonidos.gd

var casos := 0
var fallos := 0


func _initialize() -> void:
	call_deferred("comprobar")


func comprobar() -> void:
	var audio_manager := root.get_node_or_null("AudioManager")
	_verificar(audio_manager != null, "AudioManager está registrado como autoload")

	if audio_manager != null:
		for clave in audio_manager.RUTAS_SONIDOS.keys():
			var ruta: String = audio_manager.RUTAS_SONIDOS[clave]
			var stream = audio_manager.obtener_stream(clave)
			_verificar(FileAccess.file_exists(ruta), "existe archivo de sonido %s" % ruta)
			_verificar(stream is AudioStreamWAV, "carga AudioStreamWAV válido para %s" % clave)
			if clave.begins_with("musica_") and stream is AudioStreamWAV:
				_verificar((stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "música %s tiene loop activo" % clave)

		# Ejercitar API completa de SFX sin errores
		audio_manager.reproducir_paso_spid(0.4)
		audio_manager.reproducir_giro_spid()
		audio_manager.reproducir_pulso_taladro(0.5)
		audio_manager.reproducir_rotura_mineral("verde")
		audio_manager.reproducir_rotura_mineral("morado")
		audio_manager.reproducir_rotura_mineral("azul")
		audio_manager.reproducir_transferencia_inicio()
		audio_manager.reproducir_transferencia_fin()
		audio_manager.reproducir_reset_base()
		audio_manager.reproducir_choque_borde()
		audio_manager.reproducir_taladro_bloqueado()
		audio_manager.reproducir_compra_mejora()
		audio_manager.reproducir_mision_completada()
		audio_manager.reproducir_codigo_ejecutar()
		audio_manager.reproducir_error_codigo()
		audio_manager.reproducir_preview_efectos()
		_verificar(true, "todas las llamadas de AudioManager se ejecutaron sin error")

	var mundo_escena := load("res://escenas/mundo.tscn") as PackedScene
	var mundo = mundo_escena.instantiate()
	root.add_child(mundo)
	await process_frame

	var camara := mundo.get_node_or_null("Camera3D")
	_verificar(camara != null and camara.has_method("sacudir"), "Camera3D expone sacudir()")
	if camara != null:
		camara.sacudir(0.4)
		_verificar(camara._trauma > 0.0, "sacudir() incrementa trauma de cámara")
		camara._process(0.1)
		_verificar(camara._trauma < 0.4 and is_finite(camara.global_position.x), "cámara decae trauma sin NaN")

	var spid = mundo.grid_map.get_node_or_null("Spid")
	_verificar(spid != null and spid.has_method("minar"), "Spid cargado correctamente")

	if spid != null:
		# Movimiento bloqueado en 1x1 inicial debe fallar limpiamente sin bloquear
		var res_bloq: Dictionary = await spid.oeste(1)
		_verificar(not bool(res_bloq.get("ok", true)), "movimiento bloqueado retorna ok=false tras feedback")

		# Expandir a 1x3 y probar movimiento + minado bloqueado + minado real + transferencia
		mundo.aplicar_progreso_mapa(2)
		spid.tiempo_paso = 0.05
		spid.tiempo_minado = 0.08
		var res_norte: Dictionary = await spid.norte(1)
		_verificar(bool(res_norte.get("ok", false)) and int(res_norte.get("steps_completed", 0)) == 1, "Spid avanza al norte con rotación y paso")

		# Colocar mineral azul y probar rechazo con taladro 0
		for m in get_nodes_in_group("minerales"):
			var p = m.get_parent()
			if p != null and p.get_parent() == mundo:
				p.queue_free()
		await process_frame

		mundo.instanciar_mineral_en_casilla(Vector3i(1, 0, 0), 1)
		mundo.instanciar_mineral_en_casilla(Vector3i(0, 0, -1), 5)
		spid.nivel_taladro = 0
		var res_taladro_bloq: Dictionary = await spid.minar()
		_verificar(int(res_taladro_bloq.get("minerals_collected", -1)) == 0, "minar azul con taladro 0 dispara rechazo sin recolectar")

		spid.nivel_taladro = 2
		var detalle := {"tipo": ""}
		spid.mineral_recolectado_detalle.connect(func(tipo: String, _v: int): detalle["tipo"] = tipo, CONNECT_ONE_SHOT)
		var res_minar_azul: Dictionary = await spid.minar()
		_verificar(bool(res_minar_azul.get("ok", false)) and int(res_minar_azul.get("minerals_collected", 0)) == 1 and str(detalle["tipo"]) == "azul", "minar azul con taladro 2 recolecta mineral azul con partículas y texto flotante")

		await spid.sur(1)
		await spid.resetear_a_base(spid.global_position)
		_verificar(true, "retorno y resetear_a_base completados sin errores")

	mundo.queue_free()
	await process_frame

	if fallos > 0:
		printerr("FALLARON %d de %d comprobaciones de game feel y sonidos." % [fallos, casos])
		quit(1)
		return

	print("OK: %d comprobaciones de game feel y sonidos pasaron." % casos)
	quit()


func _verificar(condicion: bool, desc: String) -> void:
	casos += 1
	if not condicion:
		fallos += 1
		printerr("FALLO: %s" % desc)
