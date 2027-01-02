extends CharacterBody3D

signal mineral_recolectado(cantidad)
signal mineral_recolectado_detalle(tipo: String, valor: int)
signal mineral_minado(celda: Vector3i)
signal minado_bloqueado_taladro(tipo_mineral: String, nivel_requerido: int, nivel_actual: int)

const COLORES_MINERAL := {
	"verde": Color(0.18, 0.96, 0.36),
	"morado": Color(0.76, 0.34, 1.0),
	"azul": Color(0.24, 0.76, 1.0),
}

# Distancia de cada paso en unidades 3D (el tamaño de tu casilla)
var paso_distancia: float = 2.0

# Control de la cola de movimiento
var cola_instrucciones: Array = []
var esta_moviendose: bool = false
var tiempo_minado: float = 3.0
var tiempo_paso: float = 0.4
var nivel_taladro: int = 0
var animation_player: AnimationPlayer
var apariencia: Node3D
var _apariencia_base_pos: Vector3 = Vector3.ZERO
var _apariencia_base_scale: Vector3 = Vector3.ONE
var _tween_apariencia: Tween


func _ready() -> void:
	apariencia = get_node_or_null("Apariencia") as Node3D
	if apariencia != null:
		_apariencia_base_pos = apariencia.position
		_apariencia_base_scale = apariencia.scale

	animation_player = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation_player:
		var anim_idle = animation_player.get_animation("idle")
		if anim_idle:
			anim_idle.loop_mode = Animation.LOOP_LINEAR
		var anim_walk = animation_player.get_animation("caminar")
		if anim_walk:
			anim_walk.loop_mode = Animation.LOOP_LINEAR
		var anim_minar = animation_player.get_animation("minar")
		if anim_minar:
			anim_minar.loop_mode = Animation.LOOP_LINEAR
		if animation_player.has_animation("idle"):
			animation_player.play("idle")


# --- FUNCIONES DE MOVIMIENTO (Aceptan cantidad de pasos) ---

func norte(pasos: int = 1) -> Dictionary:
	for i in range(pasos):
		cola_instrucciones.append(Vector3.FORWARD)

	return await _intentar_mover()


func sur(pasos: int = 1) -> Dictionary:
	for i in range(pasos):
		cola_instrucciones.append(Vector3.BACK)

	return await _intentar_mover()


func oeste(pasos: int = 1) -> Dictionary:
	for i in range(pasos):
		cola_instrucciones.append(Vector3.LEFT)

	return await _intentar_mover()


func este(pasos: int = 1) -> Dictionary:
	for i in range(pasos):
		cola_instrucciones.append(Vector3.RIGHT)

	return await _intentar_mover()


func mover(direccion: String, pasos: int = 1) -> Dictionary:
	var dir_limpia := direccion.strip_edges().to_lower().replace('"', '').replace("'", "")
	match dir_limpia:
		"norte":
			return await norte(pasos)
		"sur":
			return await sur(pasos)
		"este":
			return await este(pasos)
		"oeste":
			return await oeste(pasos)
		_:
			return {
				"ok": false,
				"error_type": "ejecucion",
				"message": "Dirección desconocida en spid.mover(): '" + direccion + "'. Usa 'norte', 'sur', 'este' u 'oeste'.",
				"steps_completed": 0
			}


func _intentar_mover() -> Dictionary:
	var pasos_completados := 0

	if esta_moviendose:
		return {
			"ok": false,
			"error_type": "ejecucion",
			"message": "Spid ya está ejecutando otro movimiento.",
			"steps_completed": pasos_completados
		}

	esta_moviendose = true
	if animation_player and animation_player.has_animation("caminar"):
		animation_player.play("caminar")

	while cola_instrucciones.size() > 0:
		var direccion: Vector3 = cola_instrucciones.pop_front()
		var destino := global_position + direccion * paso_distancia

		if not _destino_esta_desbloqueado(destino):
			cola_instrucciones.clear()
			esta_moviendose = false
			if animation_player and animation_player.has_animation("idle"):
				animation_player.play("idle")
			_animar_choque_borde(direccion)

			return {
				"ok": false,
				"error_type": "ejecucion",
				"message": (
					"Movimiento bloqueado: esa casilla todavía no está disponible."
				),
				"steps_completed": pasos_completados
			}

		_rotar_hacia(direccion, minf(0.14, tiempo_paso * 0.42))
		if AudioManager != null:
			AudioManager.reproducir_paso_spid(tiempo_paso)
		_emitir_particulas_impacto(
			global_position + Vector3(0.0, 0.08, 0.0),
			Color(0.68, 0.66, 0.62),
			6,
			1.1,
			0.32
		)
		_animar_impulso_paso(tiempo_paso)

		var tween := create_tween()
		tween.tween_property(
			self,
			"global_position",
			destino,
			tiempo_paso
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

		await tween.finished
		pasos_completados += 1

	esta_moviendose = false
	if animation_player and animation_player.has_animation("idle"):
		animation_player.play("idle")

	return {
		"ok": true,
		"error_type": "",
		"message": "",
		"steps_completed": pasos_completados
	}


func _destino_esta_desbloqueado(destino_global: Vector3) -> bool:
	var grid_map := get_parent() as GridMap
	if grid_map == null:
		push_warning("El Spid debe ser hijo de un GridMap para validar sus límites.")
		return false

	var destino_local := grid_map.to_local(destino_global)
	var casilla := grid_map.local_to_map(destino_local)
	# El movimiento es horizontal; ignoramos cualquier variación de altura del modelo.
	casilla.y = 0
	return grid_map.get_cell_item(casilla) != GridMap.INVALID_CELL_ITEM

# --- SENSORES ---
func hay_mineral() -> bool:
	return _obtener_nodo_mineral_actual() != null


func valor_mineral() -> int:
	var nodo := _obtener_nodo_mineral_actual()
	if nodo == null:
		return 0
	return int(nodo.get_meta("valor_mineral", 1))


func tipo_mineral() -> String:
	var nodo := _obtener_nodo_mineral_actual()
	if nodo == null:
		return "ninguno"
	return str(nodo.get_meta("tipo_mineral", "verde"))


func pos_x() -> int:
	var grid_map := get_parent() as GridMap
	if grid_map == null:
		return 0
	var celda := grid_map.local_to_map(grid_map.to_local(global_position))
	return int(celda.x)


func pos_y() -> int:
	var grid_map := get_parent() as GridMap
	if grid_map == null:
		return 0
	var celda := grid_map.local_to_map(grid_map.to_local(global_position))
	return int(-celda.z)


func _obtener_nodo_mineral_actual() -> Node3D:
	var grid_map := get_parent() as GridMap
	if grid_map == null:
		return null
	var posicion_spid_local := grid_map.to_local(global_position)
	var casilla_spid := grid_map.local_to_map(posicion_spid_local)
	casilla_spid.y = 0
	var minerales_en_mapa := get_tree().get_nodes_in_group("minerales")
	for mineral in minerales_en_mapa:
		var nodo_mineral := mineral.get_parent() as Node3D
		if nodo_mineral == null or nodo_mineral.is_queued_for_deletion():
			continue
		var posicion_mineral_local := grid_map.to_local(nodo_mineral.global_position)
		var casilla_mineral := grid_map.local_to_map(posicion_mineral_local)
		casilla_mineral.y = 0
		if casilla_spid == casilla_mineral:
			return nodo_mineral
	return null

func tiene_espacio() -> bool:
	var interfaz := get_tree().current_scene.get_node_or_null("CanvasLayer") if get_tree().current_scene != null else null
	if interfaz != null:
		return int(interfaz.minerales_spid) < int(interfaz.CAPACIDAD_SPID)
	return true

func en_base() -> bool:
	var nodo = get_parent()
	while nodo != null and not nodo.has_method("spid_esta_en_casilla_transferencia"):
		nodo = nodo.get_parent()
	if nodo != null:
		return nodo.spid_esta_en_casilla_transferencia(self)
	return false

func minerales_en_nave() -> int:
	var interfaz := get_tree().current_scene.get_node_or_null("CanvasLayer") if get_tree().current_scene != null else null
	if interfaz != null:
		return int(interfaz.minerales_nave)
	return 0


func verdes_en_nave() -> int:
	var interfaz := get_tree().current_scene.get_node_or_null("CanvasLayer") if get_tree().current_scene != null else null
	if interfaz != null and "nave_colores" in interfaz:
		return int(interfaz.nave_colores.get("verde", 0))
	return 0


func morados_en_nave() -> int:
	var interfaz := get_tree().current_scene.get_node_or_null("CanvasLayer") if get_tree().current_scene != null else null
	if interfaz != null and "nave_colores" in interfaz:
		return int(interfaz.nave_colores.get("morado", 0))
	return 0


func azules_en_nave() -> int:
	var interfaz := get_tree().current_scene.get_node_or_null("CanvasLayer") if get_tree().current_scene != null else null
	if interfaz != null and "nave_colores" in interfaz:
		return int(interfaz.nave_colores.get("azul", 0))
	return 0

func minerales_en_spid() -> int:
	var interfaz := get_tree().current_scene.get_node_or_null("CanvasLayer") if get_tree().current_scene != null else null
	if interfaz != null:
		return int(interfaz.minerales_spid)
	return 0

func minerales_en_rover() -> int:
	return minerales_en_spid()

func tamano_mundo() -> int:
	var nodo = get_parent()
	while nodo != null and not nodo.has_method("get_map_tier"):
		nodo = nodo.get_parent()
	if nodo == null and get_tree() != null and get_tree().current_scene != null:
		nodo = get_tree().current_scene
	if nodo != null and nodo.has_method("get_map_tier"):
		var tier: int = nodo.get_map_tier()
		if tier >= 9:
			return 5
		elif tier >= 8:
			return 4
		elif tier >= 6:
			return 3
		elif tier >= 4:
			return 2
		elif tier >= 3:
			return 2
		elif tier >= 2:
			return 2
		elif tier >= 1:
			return 1
	return 2

static func nivel_taladro_requerido(tipo: String) -> int:
	match tipo.strip_edges().to_lower():
		"morado":
			return 1
		"azul":
			return 2
		_:
			return 0


func puede_minar() -> bool:
	var tipo_m := tipo_mineral()
	if tipo_m == "ninguno":
		return false
	return nivel_taladro >= nivel_taladro_requerido(tipo_m)


func minar() -> Dictionary:
	var grid_map := get_parent() as GridMap
	if grid_map == null:
		return {
			"ok": false,
			"error_type": "ejecucion",
			"message": "No se pudo comprobar la casilla actual dspid.",
			"minerals_collected": 0,
			"steps_completed": 0
		}

	var posicion_spid_local := grid_map.to_local(global_position)
	var casilla_spid := grid_map.local_to_map(posicion_spid_local)
	casilla_spid.y = 0
	var minerales_en_mapa := get_tree().get_nodes_in_group("minerales")

	for mineral in minerales_en_mapa:
		var nodo_mineral := mineral.get_parent() as Node3D
		if nodo_mineral == null:
			continue

		var posicion_mineral_local := grid_map.to_local(
			nodo_mineral.global_position
		)
		var casilla_mineral := grid_map.local_to_map(posicion_mineral_local)
		casilla_mineral.y = 0

		if casilla_spid == casilla_mineral:
			var tipo_m: String = str(nodo_mineral.get_meta("tipo_mineral", "verde"))
			var nivel_req: int = nivel_taladro_requerido(tipo_m)
			var pos_encima_mineral := _obtener_posicion_encima_mineral(nodo_mineral)
			var color_crystal: Color = COLORES_MINERAL.get(tipo_m, COLORES_MINERAL["verde"])

			if nivel_taladro < nivel_req:
				print("Potencia de Taladro Nv. %d insuficiente para mineral %s (requiere Nv. %d)." % [nivel_taladro, tipo_m, nivel_req])
				minado_bloqueado_taladro.emit(tipo_m, nivel_req, nivel_taladro)
				if AudioManager != null:
					AudioManager.reproducir_taladro_bloqueado()
				_sacudir_camara(0.24)
				_emitir_particulas_impacto(pos_encima_mineral, Color(1.0, 0.45, 0.16), 12, 2.3, 0.42)
				await get_tree().create_timer(0.25).timeout
				return {
					"ok": true,
					"error_type": "",
					"message": "Mineral %s requiere Potencia de Taladro Nv. %d." % [tipo_m, nivel_req],
					"minerals_collected": 0,
					"steps_completed": 0
				}

			print("Spid posicionado. Iniciando protocolo de minería...")
			if animation_player and animation_player.has_animation("minar"):
				animation_player.play("minar")

			await _ejecutar_pulsos_minado(nodo_mineral, pos_encima_mineral, color_crystal, tiempo_minado)

			if animation_player and animation_player.has_animation("idle"):
				animation_player.play("idle")

			var valor: int = int(nodo_mineral.get_meta("valor_mineral", 1))
			if is_instance_valid(nodo_mineral):
				nodo_mineral.queue_free()

			if AudioManager != null:
				AudioManager.reproducir_rotura_mineral(tipo_m)

			var cantidad_chispas := 18 if valor == 1 else (24 if valor == 3 else 32)
			var trauma_rotura := 0.16 if valor == 1 else (0.24 if valor == 3 else 0.34)
			_emitir_particulas_impacto(pos_encima_mineral, color_crystal, cantidad_chispas, 2.8, 0.55)
			_mostrar_texto_flotante("+%d" % valor, pos_encima_mineral + Vector3(0.0, 0.25, 0.0), color_crystal)
			_sacudir_camara(trauma_rotura)

			mineral_minado.emit(casilla_spid)
			mineral_recolectado_detalle.emit(tipo_m, valor)
			mineral_recolectado.emit(valor)
			MissionService.evaluar_objetivo(valor)

			print("Mineral recolectado correctamente (+%d)." % valor)

			return {
				"ok": true,
				"error_type": "",
				"message": "",
				"minerals_collected": valor,
				"steps_completed": 0
			}

	print("Error: No hay ningún mineral en esta casilla.")

	return {
		"ok": false,
		"error_type": "ejecucion",
		"message": "No existe un mineral en la casilla actual.",
		"minerals_collected": 0,
		"steps_completed": 0
	}


func resetear_a_base(posicion_global: Vector3) -> void:
	cola_instrucciones.clear()
	esta_moviendose = false
	rotation = Vector3.ZERO
	if AudioManager != null:
		AudioManager.reproducir_reset_base()
	_emitir_particulas_impacto(global_position + Vector3(0.0, 0.3, 0.0), Color(0.45, 0.88, 1.0), 12, 2.0, 0.4)
	if apariencia != null:
		var tw_ap := create_tween().set_parallel(true)
		tw_ap.tween_property(apariencia, "rotation", Vector3.ZERO, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw_ap.tween_property(apariencia, "position", _apariencia_base_pos, 0.25)
		tw_ap.tween_property(apariencia, "scale", _apariencia_base_scale, 0.25)
	if animation_player and animation_player.has_animation("idle"):
		animation_player.play("idle")
	var tween := create_tween()
	tween.tween_property(self, "global_position", posicion_global, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tween.finished
	_emitir_particulas_impacto(posicion_global + Vector3(0.0, 0.25, 0.0), Color(0.55, 0.96, 0.65), 10, 1.6, 0.35)


func animar_transferencia() -> void:
	if AudioManager != null:
		AudioManager.reproducir_transferencia_inicio()

	if animation_player and animation_player.has_animation("transferir"):
		animation_player.play("transferir")
		await animation_player.animation_finished
		if animation_player.has_animation("idle"):
			animation_player.play("idle")
	else:
		await get_tree().create_timer(2.5).timeout

	if AudioManager != null:
		AudioManager.reproducir_transferencia_fin()
	_sacudir_camara(0.14)


func transferir() -> void:
	await animar_transferencia()


# --- GAME FEEL: ROTACIÓN, PARTÍCULAS Y CÁMARA ---


func _rotar_hacia(direccion: Vector3, duracion: float) -> void:
	if apariencia == null or not is_inside_tree():
		return
	var yaw_objetivo := atan2(direccion.x, direccion.z)
	var diff := wrapf(yaw_objetivo - apariencia.rotation.y, -PI, PI)
	if absf(diff) < 0.02:
		return
	if absf(diff) > 0.15 and AudioManager != null:
		AudioManager.reproducir_giro_spid()
	var tw := create_tween()
	tw.tween_property(apariencia, "rotation:y", apariencia.rotation.y + diff, maxf(duracion, 0.04)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _animar_impulso_paso(duracion: float) -> void:
	if apariencia == null or not is_inside_tree():
		return
	if _tween_apariencia != null and _tween_apariencia.is_valid():
		_tween_apariencia.kill()
	var half := maxf(duracion * 0.45, 0.03)
	var rest := maxf(duracion - half, 0.03)
	_tween_apariencia = create_tween()
	_tween_apariencia.set_parallel(true)
	_tween_apariencia.tween_property(apariencia, "position:y", _apariencia_base_pos.y + 0.075, half).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween_apariencia.tween_property(apariencia, "rotation:x", 0.09, half).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween_apariencia.tween_property(apariencia, "scale", _apariencia_base_scale * Vector3(0.96, 1.05, 0.96), half)
	_tween_apariencia.chain().set_parallel(true)
	_tween_apariencia.tween_property(apariencia, "position:y", _apariencia_base_pos.y, rest).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween_apariencia.tween_property(apariencia, "rotation:x", 0.0, rest).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween_apariencia.tween_property(apariencia, "scale", _apariencia_base_scale, rest).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _animar_choque_borde(direccion: Vector3) -> void:
	_rotar_hacia(direccion, 0.08)
	if AudioManager != null:
		AudioManager.reproducir_choque_borde()
	_sacudir_camara(0.20)
	_emitir_particulas_impacto(global_position + direccion * 0.55 + Vector3(0.0, 0.25, 0.0), Color(1.0, 0.52, 0.20), 10, 2.0, 0.35)
	if apariencia == null or not is_inside_tree():
		return
	if _tween_apariencia != null and _tween_apariencia.is_valid():
		_tween_apariencia.kill()
	var empuje := Vector3(direccion.x, 0.0, direccion.z) * 0.16
	_tween_apariencia = create_tween()
	_tween_apariencia.tween_property(apariencia, "position", _apariencia_base_pos + empuje, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween_apariencia.tween_property(apariencia, "position", _apariencia_base_pos - empuje * 0.4, 0.08).set_trans(Tween.TRANS_QUAD)
	_tween_apariencia.tween_property(apariencia, "position", _apariencia_base_pos, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _obtener_posicion_encima_mineral(nodo_mineral: Node3D) -> Vector3:
	if is_instance_valid(nodo_mineral):
		var mesh := nodo_mineral.get_node_or_null("MeshInstance3D") as Node3D
		if mesh != null:
			return mesh.global_position + Vector3(0.0, 0.42, 0.0)
		return nodo_mineral.global_position + Vector3(0.0, 0.96, 0.0)
	return global_position + Vector3(0.0, 0.5, 0.0)


func _ejecutar_pulsos_minado(
	nodo_mineral: Node3D,
	pos_encima_mineral: Vector3,
	color_crystal: Color,
	duracion_total: float
) -> void:
	var restante := maxf(duracion_total, 0.05)
	var intervalo := 0.26
	var mesh_mineral := nodo_mineral.get_node_or_null("MeshInstance3D") as Node3D if is_instance_valid(nodo_mineral) else null
	var escala_base_m := mesh_mineral.scale if mesh_mineral != null else Vector3.ONE * 0.5
	var pos_base_m := mesh_mineral.position if mesh_mineral != null else Vector3.ZERO

	while restante > 0.001 and is_inside_tree():
		var paso := minf(intervalo, restante)
		var progreso := 1.0 - (restante / maxf(duracion_total, 0.05))
		if AudioManager != null:
			AudioManager.reproducir_pulso_taladro(progreso)
		_emitir_particulas_impacto(pos_encima_mineral, color_crystal, 5, 1.55, 0.32)

		if apariencia != null:
			var jitter_x := randf_range(-0.04, 0.04)
			var jitter_z := randf_range(-0.04, 0.04)
			apariencia.position = _apariencia_base_pos + Vector3(jitter_x, 0.0, jitter_z)
			apariencia.rotation.x = 0.07 + 0.04 * sin(progreso * TAU * 2.0)

		if is_instance_valid(mesh_mineral):
			var pulso := 1.0 + 0.12 * sin(progreso * PI * 3.0)
			mesh_mineral.scale = escala_base_m * pulso
			mesh_mineral.position = pos_base_m + Vector3(randf_range(-0.03, 0.03), 0.0, randf_range(-0.03, 0.03))

		await get_tree().create_timer(paso).timeout
		restante -= paso

	if apariencia != null:
		apariencia.position = _apariencia_base_pos
		apariencia.rotation.x = 0.0
	if is_instance_valid(mesh_mineral):
		mesh_mineral.scale = escala_base_m
		mesh_mineral.position = pos_base_m


func _emitir_particulas_impacto(
	posicion_global: Vector3,
	color: Color,
	cantidad: int = 12,
	velocidad: float = 2.0,
	vida: float = 0.45
) -> void:
	if not is_inside_tree():
		return
	var contenedor := get_parent() if get_parent() != null else get_tree().current_scene
	if contenedor == null:
		return

	var particulas := CPUParticles3D.new()
	particulas.emitting = false
	particulas.one_shot = true
	particulas.explosiveness = 0.92
	particulas.local_coords = true
	particulas.amount = maxi(1, cantidad)
	particulas.lifetime = maxf(0.15, vida)
	particulas.direction = Vector3(0.0, 1.0, 0.0)
	particulas.spread = 48.0
	particulas.gravity = Vector3(0.0, -4.5, 0.0)
	particulas.initial_velocity_min = velocidad * 0.45
	particulas.initial_velocity_max = velocidad * 0.95
	particulas.scale_amount_min = 0.65
	particulas.scale_amount_max = 1.15

	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.085, 0.085, 0.085)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.4
	mesh.material = mat
	particulas.mesh = mesh

	particulas.top_level = true
	contenedor.add_child(particulas)
	particulas.global_position = posicion_global
	particulas.restart()
	particulas.emitting = true

	var timer := get_tree().create_timer(vida + 0.2)
	timer.timeout.connect(func():
		if is_instance_valid(particulas):
			particulas.queue_free()
	)


func _mostrar_texto_flotante(texto: String, posicion_global: Vector3, color: Color) -> void:
	if not is_inside_tree():
		return
	var contenedor := get_parent() if get_parent() != null else get_tree().current_scene
	if contenedor == null:
		return

	var lbl := Label3D.new()
	lbl.text = texto
	lbl.font_size = 44
	lbl.pixel_size = 0.012
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = color.lightened(0.25)
	lbl.outline_modulate = Color(0.06, 0.09, 0.14, 0.95)
	lbl.outline_size = 8

	contenedor.add_child(lbl)
	lbl.global_position = posicion_global

	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "global_position:y", posicion_global.y + 0.85, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func():
		if is_instance_valid(lbl):
			lbl.queue_free()
	)


func _obtener_camara() -> Camera3D:
	var vp := get_viewport()
	if vp == null:
		return null
	return vp.get_camera_3d()


func _sacudir_camara(intensidad: float) -> void:
	var cam := _obtener_camara()
	if cam != null and cam.has_method("sacudir"):
		cam.sacudir(intensidad)
