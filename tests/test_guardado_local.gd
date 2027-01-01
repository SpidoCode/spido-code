extends SceneTree

var casos := 0
var fallos := 0

func _initialize() -> void:
	call_deferred("comprobar")

func comprobar() -> void:
	var progress = root.get_node("ProgressService")
	var supabase = root.get_node("Supabase")
	var orig_prog_path: String = progress.local_progress_path
	var orig_code_path: String = progress.local_code_path
	var test_prog_path := "user://test_guardado_local_progress.json"
	var test_code_path := "user://test_guardado_local_code.json"

	progress.local_progress_path = test_prog_path
	progress.local_code_path = test_code_path
	for s in range(1, 4):
		progress.delete_local_slot(s)
	if FileAccess.file_exists(test_code_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_code_path))
	progress.set_active_slot(1)

	# 1. Sin sesión autenticada, save_progress guarda localmente sin peticiones HTTP
	var estado_prueba := {
		"minerals_ship": 85,
		"minerals_spid": 4,
		"minerals_by_color": {"verde": 50, "morado": 25, "azul": 10},
		"map_tier": 4,
		"unlocked_syntax": {"for": true, "while": true, "if": true, "else": true, "in range": true, "tamano_mundo": true, "listas": true},
		"current_mission_id": "telemetria_dinamica",
		"completed_missions": ["recolectar_primer_mineral", "ruta_calibracion"],
		"unlocked_knowledge": ["objeto", "metodo", "telemetria", "lista"],
		"hardware_upgrades": {"drill_tier": 2, "drill_speed": 3, "move_speed": 2, "spid_capacity": 1, "ship_capacity": 1, "refinery_mult": 1}
	}
	var guardado_ok: bool = progress.save_progress(estado_prueba)
	_verificar(guardado_ok, "save_progress guarda localmente en modo invitado")
	_verificar(progress.pending_operation.is_empty() and progress.pending_save_progress.is_empty(), "modo invitado no inicia operaciones remotas")
	_verificar(progress.has_local_progress_file(), "detecta archivo de progreso local en disco")

	# 2. Limpiar memoria y restaurar desde disco conservando colores, hardware y sintaxis nuevas
	progress.clear_progress()
	_verificar(not progress.has_loaded_progress(), "clear_progress limpia caché en memoria")
	var carga_ok: bool = progress.load_local_progress(false)
	_verificar(carga_ok and progress.has_local_session(), "load_local_progress restaura sesión local")
	var recargado: Dictionary = progress.get_current_progress()
	_verificar(int(recargado.get("minerals_ship", 0)) == 85, "restaura minerals_ship")
	_verificar(int(recargado.get("minerals_by_color", {}).get("morado", 0)) == 25 and int(recargado.get("minerals_by_color", {}).get("azul", 0)) == 10, "restaura inventario por color")
	_verificar(int(recargado.get("hardware_upgrades", {}).get("drill_tier", 0)) == 2 and int(recargado.get("hardware_upgrades", {}).get("drill_speed", 0)) == 3, "restaura drill_tier y drill_speed")
	_verificar(bool(recargado.get("unlocked_syntax", {}).get("listas", false)) and bool(recargado.get("unlocked_syntax", {}).get("tamano_mundo", false)), "restaura sintaxis avanzadas")
	_verificar("telemetria" in recargado.get("unlocked_knowledge", []) and "lista" in recargado.get("unlocked_knowledge", []), "restaura conocimientos nuevos")

	# 3. Payload remoto omite minerals_by_color para mantener compatibilidad con esquema Supabase
	var remoto: Dictionary = progress._payload_remoto(recargado)
	_verificar(not remoto.has("minerals_by_color") and remoto.has("hardware_upgrades"), "_payload_remoto excluye minerals_by_color y conserva hardware_upgrades")

	# 4. Guardado y separación de código por jugador (guest vs UUID autenticado)
	var codigo_guest := "while True:\n    if spid.puede_minar():\n        spid.minar()\n    spid.norte()"
	_verificar(progress.save_local_code(codigo_guest), "guarda código de consola en modo invitado")
	_verificar(progress.load_local_code() == codigo_guest, "carga exactamente el código guardado del invitado")

	supabase.access_token = "token-test"
	supabase.current_user = {"id": "550e8400-e29b-41d4-a716-446655440000"}
	_verificar(progress.load_local_code() == "", "usuario autenticado no hereda código de invitado")
	_verificar(progress.save_local_code("spid.este()"), "guarda código bajo UUID de usuario autenticado")
	_verificar(progress.load_local_code() == "spid.este()", "carga código de usuario autenticado")
	supabase.access_token = ""
	supabase.current_user = {}
	_verificar(progress.load_local_code() == codigo_guest, "código de invitado permanece intacto tras cerrar sesión")

	# 5. Guardar en 3 ranuras independientes (progreso + código por ranura)
	for s in range(1, 4):
		progress.delete_local_slot(s)
	_verificar(progress.get_first_empty_slot() == 1, "primera ranura vacía es 1")
	_verificar(progress.save_local_slot(1, {"minerals_ship": 11, "map_tier": 1, "unlocked_syntax": {}}, "spid.norte()"), "guarda ranura 1")
	_verificar(progress.save_local_slot(2, {"minerals_ship": 22, "map_tier": 3, "unlocked_syntax": {"if": true}}, "spid.este()"), "guarda ranura 2")
	_verificar(progress.save_local_slot(3, {"minerals_ship": 33, "map_tier": 8, "unlocked_syntax": {"for": true}}, "spid.minar()"), "guarda ranura 3")
	_verificar(progress.get_first_empty_slot() == 0, "sin ranuras vacías cuando las 3 están ocupadas")
	_verificar(progress.get_local_slot_summary(2).get("sector_label", "") == "3×3" and int(progress.get_local_slot_summary(3).get("minerals_ship", 0)) == 33, "resumen de ranuras 2 y 3 correcto")
	_verificar(progress.load_local_slot(2, false) and int(progress.get_current_progress().get("minerals_ship", 0)) == 22 and progress.load_local_code() == "spid.este()", "cargar ranura 2 restaura progreso y código propios")
	for s in range(1, 4):
		progress.delete_local_slot(s)

	# 6. MenuPausa real en mundo.tscn: botones GUARDAR PARTIDA y CARGAR PARTIDA con 3 ranuras
	progress.set_active_slot(1)
	progress.local_session_active = true
	var mundo_escena := load("res://escenas/mundo.tscn") as PackedScene
	var mundo = mundo_escena.instantiate()
	root.add_child(mundo)
	await process_frame
	var ui = mundo.get_node_or_null("CanvasLayer")
	var menu_pausa = mundo.get_node_or_null("CanvasLayer/MenuPausa")
	_verificar(ui != null and ui.boton_pausa != null and menu_pausa != null, "mundo.tscn integra botón PAUSA y MenuPausa real")
	_verificar(menu_pausa.boton_guardar_partida != null and menu_pausa.boton_cargar_partida != null, "MenuPausa incluye GUARDAR PARTIDA y CARGAR PARTIDA")
	ui.caja_codigo.text = "spid.minar()\nspid.transferir()"
	ui.nave_colores["verde"] = 14
	ui.minerales_nave = 14
	menu_pausa.abrir_pausa()
	_verificar(menu_pausa.visible and menu_pausa.boton_cargar_partida.disabled, "MenuPausa abre y deshabilita Cargar sin ranuras guardadas")
	menu_pausa._abrir_panel_slots("guardar")
	_verificar(menu_pausa._titulo_slots.text == "GUARDAR PARTIDA", "título de guardado en pausa sin '(3 RANURAS)'")
	var st_guardar := menu_pausa.boton_guardar_partida.get_theme_stylebox("normal") as StyleBoxFlat
	var st_cfg := menu_pausa.boton_configuracion.get_theme_stylebox("normal") as StyleBoxFlat
	var st_salir := menu_pausa.boton_salir_menu.get_theme_stylebox("normal") as StyleBoxFlat
	_verificar(
		st_guardar != null and st_cfg != null and st_salir != null
		and st_guardar.bg_color == st_cfg.bg_color and st_guardar.bg_color == st_salir.bg_color
		and menu_pausa.boton_guardar_partida.get_theme_color("font_color") == menu_pausa.boton_configuracion.get_theme_color("font_color")
		and menu_pausa.boton_guardar_partida.get_theme_color("font_color") == menu_pausa.boton_salir_menu.get_theme_color("font_color"),
		"los 4 botones de pausa unifican estilo PrimaryButton"
	)
	menu_pausa._on_slot_guardar_pressed(2)
	_verificar(progress.has_local_slot(2) and progress.get_active_slot() == 2 and not menu_pausa.boton_cargar_partida.disabled, "guardar en Ranura 2 desde MenuPausa persiste progreso y código")
	_verificar(progress.load_local_code("main", 2) == "spid.minar()\nspid.transferir()", "Ranura 2 conserva el código de consola")
	menu_pausa._on_boton_configuracion_pressed()
	_verificar(menu_pausa._config_menu != null and is_instance_valid(menu_pausa._config_menu), "Configuración en MenuPausa abre CanvasLayer sin error de tipo")
	if menu_pausa._config_menu != null:
		menu_pausa._config_menu._on_cerrar_pressed()
	await process_frame
	menu_pausa._alternar_menu_pausa()
	_verificar(not menu_pausa.visible and not paused, "cerrar MenuPausa despausa el árbol")
	mundo.queue_free()
	await process_frame

	# 7. Menú de inicio: botón Cargar Partida y modal de 3 ranuras
	var menu_escena := load("res://escenas/menu_inicio.tscn") as PackedScene
	var menu = menu_escena.instantiate()
	root.add_child(menu)
	await process_frame
	_verificar(menu.boton_cargar_partida != null and not menu.boton_cargar_partida.disabled, "menu_inicio habilita Cargar Partida cuando hay alguna ranura guardada")
	menu._abrir_panel_slots_inicio("cargar")
	_verificar(menu._panel_slots.visible and menu._lista_slots.get_child_count() == 3, "menu_inicio muestra las 3 ranuras de carga")
	for s in range(1, 4):
		progress.delete_local_slot(s)
	menu.actualizar_estado_autenticacion()
	_verificar(menu.boton_cargar_partida.disabled and menu.boton_jugar.text == "Nueva Partida", "menu_inicio deshabilita Cargar Partida sin ranuras guardadas")
	menu.queue_free()
	await process_frame

	# 8. Limpieza de datos temporales
	for s in range(1, 4):
		progress.delete_local_slot(s)
	progress.set_active_slot(1)
	if FileAccess.file_exists(test_code_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_code_path))
	progress.local_progress_path = orig_prog_path
	progress.local_code_path = orig_code_path

	if fallos > 0:
		printerr("FALLARON %d de %d comprobaciones de guardado local." % [fallos, casos])
		quit(1)
		return

	print("OK: %d comprobaciones de guardado local de progreso y código pasaron." % casos)
	quit()

func _verificar(condicion: bool, desc: String) -> void:
	casos += 1
	if not condicion:
		fallos += 1
		printerr("FALLO: %s" % desc)
