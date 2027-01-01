extends SceneTree

var casos := 0
var fallos := 0
var final_emitido := 0

func _initialize() -> void:
	call_deferred("comprobar")

func comprobar() -> void:
	var misiones = root.get_node("MissionService")
	var sintaxis = root.get_node("GestorSintaxis")
	var progreso = root.get_node("ProgressService")
	progreso.clear_progress()
	progreso.local_persistence_enabled = false
	sintaxis.aplicar_sintaxis_desbloqueada({
		"for": true, "while": true, "if": true, "else": true, "in range": true,
		"tamano_mundo": true, "listas": true, "def": true, "parametros_def": true, "tiene_espacio": true
	})

	if not misiones.campana_finalizada.is_connected(_on_campana_finalizada):
		misiones.campana_finalizada.connect(_on_campana_finalizada)

	# 1. protocolo_maestro avanza hacia comprar_sector_6x6
	misiones.completed_missions = ["barrido_columnas", "comprar_protocolo_maestro"]
	misiones.iniciar_protocolo_maestro()
	misiones.evaluar_programa({
		"objective_id": "protocolo_maestro",
		"success": true,
		"code": "def ciclo():\n    spid.minar()\nwhile True:\n    ciclo()",
		"functions_defined": ["ciclo"],
		"loop_count": 1,
		"minerals_collected": 8,
		"minerals_transferred": 8,
		"errors": []
	})
	_verificar(misiones.objective_id == "comprar_sector_6x5", "protocolo_maestro transiciona a comprar_sector_6x5")

	# 2. Comprar Sector 6x5 -> 6x6 -> cuota_industrial_6x6 -> 6x7 -> 7x7 -> 8x7 -> 8x8 -> Reactor
	var mundo_escena := load("res://escenas/mundo.tscn") as PackedScene
	var mundo = mundo_escena.instantiate()
	root.add_child(mundo)
	await process_frame

	mundo.aplicar_progreso_mapa(7)
	misiones.iniciar_mision_comprar_sector_6x5()
	var ui = mundo.get_node_or_null("CanvasLayer")
	ui.nave_colores = {"verde": 5000, "morado": 2500, "azul": 1200}
	ui.minerales_nave = 8700

	ui._on_button_sector_6x5_pressed()
	_verificar(mundo.mapa_6x5_desbloqueado and misiones.objective_id == "comprar_sector_6x6", "comprar Sector 6x5 habilita comprar_sector_6x6")

	ui._on_button_sector_6x6_pressed()
	_verificar(mundo.mapa_6x6_desbloqueado and misiones.objective_id == "cuota_industrial_6x6", "comprar Sector 6x6 inicia cuota_industrial_6x6")

	misiones.evaluar_programa({
		"objective_id": "cuota_industrial_6x6",
		"success": true,
		"code": "def extraer():\n    spid.minar()\nwhile True:\n    extraer()",
		"functions_defined": ["extraer"],
		"loop_count": 1,
		"minerals_collected": 20,
		"minerals_transferred": 20,
		"errors": []
	})
	_verificar(misiones.objective_id == "comprar_sector_6x7", "cuota_industrial_6x6 completada transiciona a comprar_sector_6x7")

	ui._on_button_sector_6x7_pressed()
	_verificar(mundo.mapa_6x7_desbloqueado and misiones.objective_id == "comprar_sector_7x7", "comprar Sector 6x7 habilita comprar_sector_7x7")

	ui._on_button_sector_7x7_pressed()
	_verificar(mundo.mapa_7x7_desbloqueado and misiones.objective_id == "comprar_sector_8x7", "comprar Sector 7x7 habilita comprar_sector_8x7")

	ui._on_button_sector_8x7_pressed()
	_verificar(mundo.mapa_8x7_desbloqueado and misiones.objective_id == "comprar_sector_8x8", "comprar Sector 8x7 habilita comprar_sector_8x8")

	ui._on_button_sector_8x8_pressed()
	_verificar(mundo.mapa_8x8_desbloqueado and misiones.objective_id == "comprar_reactor_salto", "comprar Sector 8x8 habilita comprar_reactor_salto")

	ui._on_button_reactor_salto_pressed()
	_verificar(int(ui.hardware_niveles.get("reactor_salto", 0)) == 1 and misiones.objective_id == "encendido_reactor", "comprar REACTOR_SALTO instala nivel 1 e inicia encendido_reactor")
	_verificar(int(ui.nave_colores["verde"]) == 810 and int(ui.nave_colores["morado"]) == 610 and int(ui.nave_colores["azul"]) == 350, "descuenta costos progresivos de 6x5..8x8 + Reactor")

	# 4. Encendido del Reactor con autonomía 8x8 emite campana_finalizada
	final_emitido = 0
	misiones.evaluar_programa({
		"objective_id": "encendido_reactor",
		"success": true,
		"code": "def ciclo():\n    if spid.tiene_espacio():\n        spid.minar()\nwhile True:\n    ciclo()",
		"functions_defined": ["ciclo"],
		"loop_count": 1,
		"minerals_collected": 25,
		"minerals_transferred": 25,
		"errors": []
	})
	_verificar(misiones.objective_completed and misiones.estado_actual == misiones.EstadoMision.COMPLETADA, "encendido_reactor completa la campaña")
	_verificar(final_emitido == 1, "encendido_reactor emite señal campana_finalizada")
	_verificar(mundo.has_method("reproducir_secuencia_despegue") and mundo.has_method("restaurar_escena_tras_despegue"), "mundo.gd expone secuencia de despegue y restauración para modo libre")

	ui._mostrar_panel_victoria()
	_verificar(ui.panel_victoria != null and ui.panel_victoria.visible, "PanelVictoria se muestra tras completar la campaña")
	ui._on_victoria_modo_libre_pressed()
	_verificar(ui.panel_victoria == null, "Modo libre cierra PanelVictoria y restaura controles")

	mundo.queue_free()
	await process_frame

	# 5. Regresión: telemetría no expande 4x3 y cargar/iniciar patrulla_lista siempre desbloquea listas
	var gestor = root.get_node("GestorSintaxis")
	gestor.aplicar_sintaxis_desbloqueada({})
	misiones.aplicar_progreso({
		"current_mission_id": "patrulla_lista",
		"map_tier": 4,
		"completed_missions": ["telemetria_dinamica"]
	})
	_verificar(gestor.esta_desbloqueada("listas") and gestor.esta_desbloqueada("tamano_mundo"), "restaurar patrulla_lista en 4x3 garantiza listas y tamano_mundo desbloqueadas")

	var mundo_3x3 = mundo_escena.instantiate()
	root.add_child(mundo_3x3)
	await process_frame
	mundo_3x3.aplicar_progreso_mapa(3)
	misiones.aplicar_progreso({
		"current_mission_id": "comprar_telemetria",
		"map_tier": 3,
		"completed_missions": ["calibracion_variables"]
	})
	var ui_3x3 = mundo_3x3.get_node_or_null("CanvasLayer")
	ui_3x3.nave_colores = {"verde": 200, "morado": 100, "azul": 0}
	ui_3x3.minerales_nave = 300
	ui_3x3._on_button_telemetria_pressed()
	_verificar(mundo_3x3.get_map_tier() == 3 and not mundo_3x3.mapa_4x3_desbloqueado, "comprar Telemetria mantiene el mapa en 3x3 hasta comprar Sector 4x3")
	mundo_3x3.queue_free()
	await process_frame
	progreso.local_persistence_enabled = true

	if fallos > 0:
		printerr("FALLARON %d de %d comprobaciones de campaña final." % [fallos, casos])
		quit(1)
		return

	print("OK: %d comprobaciones de campaña final (6x6 -> 8x8 -> Reactor -> Despegue) pasaron." % casos)
	quit()

func _on_campana_finalizada() -> void:
	final_emitido += 1

func _verificar(condicion: bool, desc: String) -> void:
	casos += 1
	if not condicion:
		fallos += 1
		printerr("FALLO: %s" % desc)
