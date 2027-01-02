extends SceneTree

var casos := 0
var fallos := 0

func _initialize() -> void:
	call_deferred("comprobar")

func comprobar() -> void:
	var mundo_escena := load("res://escenas/mundo.tscn") as PackedScene
	var mundo = mundo_escena.instantiate()
	root.add_child(mundo)
	await process_frame

	# Forzar Sector 2x3 con taladro nivel 0 y fase posterior a cuota_suministro
	var mission_service = root.get_node("MissionService")
	mission_service.objective_id = "comprar_mapa_3x3"
	var spid = mundo.grid_map.get_node_or_null("Spid")
	spid.nivel_taladro = 0
	mundo.aplicar_progreso_mapa(2)

	# Eliminar minerales existentes y colocar 2 morados simulando el soft-lock
	for m in get_nodes_in_group("minerales"):
		var p = m.get_parent()
		if p != null and p.get_parent() == mundo:
			p.queue_free()
	await process_frame

	mundo.instanciar_mineral_en_casilla(Vector3i(0, 0, -1), 3)
	mundo.instanciar_mineral_en_casilla(Vector3i(1, 0, 0), 3)

	var antes: Dictionary = mundo._contar_estado_minerales(0)
	_verificar(antes["minables"].size() == 0 and antes["bloqueados"].size() == 2, "simula escenario inicial con 2 morados bloqueados")

	mundo.garantizar_vetas_minables()
	var despues: Dictionary = mundo._contar_estado_minerales(0)
	_verificar(despues["minables"].size() >= 1 and despues["bloqueados"].size() <= 1, "garantizar_vetas_minables() desbloquea al menos 1 veta verde y limita bloqueadas a <= 1")

	# Con 1 veta bloqueada activa y taladro Nv. 0, _elegir_tipo_mineral() siempre entrega verde
	var todos_verdes := true
	for i in range(25):
		var elegido: Dictionary = mundo._elegir_tipo_mineral()
		if str(elegido.get("tipo", "")) != "verde":
			todos_verdes = false
			break
	_verificar(todos_verdes, "_elegir_tipo_mineral() nunca bloquea todas las vetas cuando ya existe 1 bloqueada")

	# Con potencia de taladro Nv. 1, los morados pasan a ser minables y los azules quedan limitados a 1 en 3x3
	spid.nivel_taladro = 1
	mundo.aplicar_progreso_mapa(3)
	for m in get_nodes_in_group("minerales"):
		var p = m.get_parent()
		if p != null and p.get_parent() == mundo:
			p.queue_free()
	await process_frame
	mundo.instanciar_mineral_en_casilla(Vector3i(0, 0, -1), 5)
	mundo.instanciar_mineral_en_casilla(Vector3i(1, 0, 0), 5)
	mundo.garantizar_vetas_minables()
	var estado_nv1: Dictionary = mundo._contar_estado_minerales(1)
	_verificar(estado_nv1["minables"].size() >= 1 and estado_nv1["bloqueados"].size() <= 1, "con Potencia de Taladro Nv. 1 convierte exceso de azules para evitar bloqueo")

	# Capacidad de nave independiente por color: Morados llenos (100/100) no bloquean Verdes
	var ui = mundo.get_node_or_null("CanvasLayer")
	ui.CAPACIDAD_NAVE = 100
	ui.nave_colores = {"verde": 20, "morado": 100, "azul": 0}
	ui.minerales_nave = 120
	ui.tolva_colores = {"verde": 4, "morado": 2, "azul": 0}
	ui.minerales_spid = 6
	var res_trans: Dictionary = await ui.procesar_transferencia()
	_verificar(
		bool(res_trans.get("ok", false))
		and int(ui.nave_colores["verde"]) == 24
		and int(ui.nave_colores["morado"]) == 100
		and int(ui.minerales_spid) == 2,
		"bodega llena de morados no bloquea la entrega de minerales verdes"
	)
	var res_lleno: Dictionary = await ui.procesar_transferencia()
	_verificar(not bool(res_lleno.get("ok", true)) and "Bodega llena" in str(res_lleno.get("message", "")), "avisa cuando la bodega del único color restante está llena")

	mundo.queue_free()
	await process_frame

	if fallos > 0:
		printerr("FALLARON %d de %d comprobaciones anti-softlock." % [fallos, casos])
		quit(1)
		return

	print("OK: %d comprobaciones anti-softlock de minerales pasaron." % casos)
	quit()

func _verificar(condicion: bool, desc: String) -> void:
	casos += 1
	if not condicion:
		fallos += 1
		printerr("FALLO: %s" % desc)
