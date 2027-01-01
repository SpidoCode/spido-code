extends Control

const ESCENA_MENU := "res://escenas/menu_inicio.tscn"
const PrimaryButton = preload("res://script/primary_button.gd")

@onready var boton_configuracion: Button = $Centro/Panel/Contenido/BotonConfiguracion
@onready var boton_salir_menu: Button = $Centro/Panel/Contenido/BotonSalirMenu
@onready var contenido: VBoxContainer = $Centro/Panel/Contenido
@onready var centro: CenterContainer = $Centro

var boton_guardar_partida: Button
var boton_cargar_partida: Button
var _config_menu: CanvasLayer
var _centro_slots: CenterContainer
var _titulo_slots: Label
var _subtitulo_slots: Label
var _estado_slots: Label
var _lista_slots: VBoxContainer
var _modo_slots: String = "guardar"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	if boton_configuracion != null:
		boton_configuracion.tooltip_text = ""
		boton_configuracion.pressed.connect(_on_boton_configuracion_pressed)
	_crear_botones_guardado_pausa()
	_unificar_botones_pausa()
	_crear_panel_slots()


func _unificar_botones_pausa() -> void:
	for btn in [boton_configuracion, boton_salir_menu]:
		if btn != null:
			btn.focus_mode = Control.FOCUS_NONE
			PrimaryButton.apply(btn)


func _crear_botones_guardado_pausa() -> void:
	if contenido == null or boton_configuracion == null:
		return
	var idx := boton_configuracion.get_index()
	boton_guardar_partida = _clonar_boton_estilo("GUARDAR PARTIDA", _on_boton_guardar_pressed)
	boton_cargar_partida = _clonar_boton_estilo("CARGAR PARTIDA", _on_boton_cargar_pressed)
	contenido.add_child(boton_guardar_partida)
	contenido.move_child(boton_guardar_partida, idx)
	contenido.add_child(boton_cargar_partida)
	contenido.move_child(boton_cargar_partida, idx + 1)


func _clonar_boton_estilo(texto: String, accion: Callable) -> Button:
	var btn := Button.new()
	btn.text = texto
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 19)
	btn.add_theme_color_override("font_color", Color(0.956863, 0.964706, 0.94902, 1))
	btn.add_theme_color_override("font_outline_color", Color(0.12549, 0.156863, 0.2, 1))
	btn.add_theme_constant_override("outline_size", 3)
	if boton_configuracion != null:
		var st_normal: StyleBox = boton_configuracion.get_theme_stylebox("normal")
		var st_hover: StyleBox = boton_configuracion.get_theme_stylebox("hover")
		if st_normal != null:
			btn.add_theme_stylebox_override("normal", st_normal)
		if st_hover != null:
			btn.add_theme_stylebox_override("hover", st_hover)
	PrimaryButton.apply(btn)
	btn.pressed.connect(accion)
	return btn


func _crear_panel_slots() -> void:
	_centro_slots = CenterContainer.new()
	_centro_slots.name = "CentroSlots"
	_centro_slots.set_anchors_preset(Control.PRESET_FULL_RECT)
	_centro_slots.hide()
	add_child(_centro_slots)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color("202833")
	st.border_color = Color("596372")
	st.set_border_width_all(3)
	st.set_corner_radius_all(18)
	st.shadow_color = Color(0.04, 0.06, 0.09, 0.92)
	st.shadow_size = 10
	st.content_margin_left = 24
	st.content_margin_right = 24
	st.content_margin_top = 22
	st.content_margin_bottom = 22
	panel.add_theme_stylebox_override("panel", st)
	_centro_slots.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	_titulo_slots = Label.new()
	_titulo_slots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_titulo_slots.add_theme_font_size_override("font_size", 24)
	_titulo_slots.add_theme_color_override("font_color", Color("F4F6F2"))
	vbox.add_child(_titulo_slots)

	_subtitulo_slots = Label.new()
	_subtitulo_slots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitulo_slots.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitulo_slots.add_theme_font_size_override("font_size", 14)
	_subtitulo_slots.add_theme_color_override("font_color", Color("9AA3AF"))
	vbox.add_child(_subtitulo_slots)

	vbox.add_child(HSeparator.new())

	_lista_slots = VBoxContainer.new()
	_lista_slots.add_theme_constant_override("separation", 10)
	vbox.add_child(_lista_slots)

	_estado_slots = Label.new()
	_estado_slots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_estado_slots.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_estado_slots.add_theme_font_size_override("font_size", 14)
	_estado_slots.add_theme_color_override("font_color", Color("8BCB91"))
	vbox.add_child(_estado_slots)

	var btn_volver := _clonar_boton_estilo("VOLVER", _cerrar_panel_slots)
	vbox.add_child(btn_volver)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _config_menu != null and is_instance_valid(_config_menu):
			if _config_menu.has_method("_on_cerrar_pressed"):
				_config_menu._on_cerrar_pressed()
			get_viewport().set_input_as_handled()
			return
		if _centro_slots != null and _centro_slots.visible:
			_cerrar_panel_slots()
			get_viewport().set_input_as_handled()
			return
		if not visible and _cerrar_modal_interfaz_abierto():
			get_viewport().set_input_as_handled()
			return
		_alternar_menu_pausa()
		get_viewport().set_input_as_handled()


func _cerrar_modal_interfaz_abierto() -> bool:
	var interfaz := get_parent()
	if interfaz == null:
		return false
	var panel_tienda = interfaz.get("panel_tienda")
	if panel_tienda != null and panel_tienda.visible and interfaz.has_method("_on_boton_cerrar_pressed"):
		interfaz._on_boton_cerrar_pressed()
		return true
	var panel_archivo = interfaz.get("panel_archivo")
	if panel_archivo != null and panel_archivo.visible and panel_archivo.has_method("cerrar"):
		panel_archivo.cerrar()
		return true
	var panel_tutorial = interfaz.get("panel_tutorial")
	if panel_tutorial != null and panel_tutorial.visible and panel_tutorial.has_method("cerrar"):
		panel_tutorial.cerrar()
		return true
	return false


func abrir_pausa() -> void:
	if not visible:
		_alternar_menu_pausa()


func _alternar_menu_pausa() -> void:
	visible = not visible
	get_tree().paused = visible
	if visible:
		if boton_cargar_partida != null:
			boton_cargar_partida.disabled = not (Supabase.is_authenticated() or ProgressService.has_any_local_progress())
		if _centro_slots != null:
			_centro_slots.hide()
		if centro != null:
			centro.show()
		get_viewport().gui_release_focus()


func _on_boton_guardar_pressed() -> void:
	_abrir_panel_slots("guardar")


func _on_boton_cargar_pressed() -> void:
	if Supabase.is_authenticated():
		_cargar_remoto_desde_pausa()
		return
	_abrir_panel_slots("cargar")


func _abrir_panel_slots(modo: String) -> void:
	_modo_slots = modo
	if _estado_slots != null:
		_estado_slots.text = ""
	if _titulo_slots != null:
		_titulo_slots.text = "GUARDAR PARTIDA" if modo == "guardar" else "CARGAR PARTIDA"
	if _subtitulo_slots != null:
		_subtitulo_slots.text = "Elige una ranura para guardar progreso y código." if modo == "guardar" else "Elige una ranura guardada para recargar la partida."
	_renderizar_slots()
	if centro != null:
		centro.hide()
	if _centro_slots != null:
		_centro_slots.show()


func _cerrar_panel_slots() -> void:
	if _centro_slots != null:
		_centro_slots.hide()
	if centro != null:
		centro.show()


func _renderizar_slots() -> void:
	if _lista_slots == null:
		return
	for child in _lista_slots.get_children():
		child.queue_free()

	var slot_activo := ProgressService.get_active_slot()
	for s in range(1, ProgressService.MAX_LOCAL_SLOTS + 1):
		var resumen: Dictionary = ProgressService.get_local_slot_summary(s)
		var existe: bool = bool(resumen.get("exists", false))

		var fila_panel := PanelContainer.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Color("2C3440") if s == slot_activo else Color("28303B")
		st.border_color = Color("6FAF78") if s == slot_activo else Color("4D5766")
		st.set_border_width_all(2)
		st.set_corner_radius_all(12)
		st.content_margin_left = 14
		st.content_margin_right = 14
		st.content_margin_top = 10
		st.content_margin_bottom = 10
		fila_panel.add_theme_stylebox_override("panel", st)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 12)
		fila_panel.add_child(hbox)

		var info_lbl := Label.new()
		info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info_lbl.add_theme_font_size_override("font_size", 15)
		var etiqueta_activa := " (Activa)" if s == slot_activo else ""
		if existe:
			var fecha := str(resumen.get("saved_at", ""))
			var extra_fecha := " · " + fecha if not fecha.is_empty() else ""
			info_lbl.text = "Ranura %d%s\nSector %s · %d Min.%s" % [
				s,
				etiqueta_activa,
				str(resumen.get("sector_label", "1×1")),
				int(resumen.get("minerals_ship", 0)),
				extra_fecha
			]
			info_lbl.add_theme_color_override("font_color", Color("F4F6F2"))
		else:
			info_lbl.text = "Ranura %d%s\nVacía" % [s, etiqueta_activa]
			info_lbl.add_theme_color_override("font_color", Color("9AA3AF"))
		hbox.add_child(info_lbl)

		var btn_accion := _clonar_boton_estilo(
			"GUARDAR" if _modo_slots == "guardar" else "CARGAR",
			_on_slot_guardar_pressed.bind(s) if _modo_slots == "guardar" else _on_slot_cargar_pressed.bind(s)
		)
		btn_accion.custom_minimum_size = Vector2(125, 42)
		if _modo_slots == "cargar" and not existe:
			btn_accion.disabled = true
		hbox.add_child(btn_accion)

		_lista_slots.add_child(fila_panel)


func _on_slot_guardar_pressed(slot_idx: int) -> void:
	var interfaz := get_parent()
	if interfaz == null or not interfaz.has_method("_guardar_partida_manual"):
		return
	var ok: bool = bool(interfaz._guardar_partida_manual(slot_idx))
	if ok:
		if _estado_slots != null:
			_estado_slots.text = "✓ Partida y código guardados en Ranura %d." % slot_idx
		if boton_cargar_partida != null:
			boton_cargar_partida.disabled = false
		_renderizar_slots()
	elif _estado_slots != null:
		_estado_slots.text = "No se pudo guardar en Ranura %d." % slot_idx


func _on_slot_cargar_pressed(slot_idx: int) -> void:
	if CodeExecutor.ejecutando:
		CodeExecutor.detener_ejecucion()
	if ProgressService.load_local_slot(slot_idx, false):
		get_tree().paused = false
		hide()
		get_tree().reload_current_scene()
	elif _estado_slots != null:
		_estado_slots.text = "No se pudo cargar la Ranura %d." % slot_idx


func _cargar_remoto_desde_pausa() -> void:
	if CodeExecutor.ejecutando:
		CodeExecutor.detener_ejecucion()
	if not ProgressService.progress_loaded.is_connected(_on_pausa_progreso_remoto_cargado):
		ProgressService.progress_loaded.connect(_on_pausa_progreso_remoto_cargado, CONNECT_ONE_SHOT)
	ProgressService.load_progress()


func _on_pausa_progreso_remoto_cargado(_progress: Dictionary) -> void:
	get_tree().paused = false
	hide()
	get_tree().reload_current_scene()


func _on_boton_configuracion_pressed() -> void:
	var MenuConfiguracion = load("res://script/menu_configuracion.gd")
	_config_menu = MenuConfiguracion.new()
	add_child(_config_menu)
	centro.hide()
	_config_menu.tree_exited.connect(func():
		_config_menu = null
		if is_inside_tree():
			centro.show()
	)


func _on_boton_salir_menu_pressed() -> void:
	var interfaz := get_parent()
	if interfaz != null and interfaz.has_method("_guardar_partida_manual"):
		interfaz._guardar_partida_manual()
	get_tree().paused = false
	get_tree().change_scene_to_file(ESCENA_MENU)


func _exit_tree() -> void:
	get_tree().paused = false
