extends Control

# Ruta hacia la escena del juego donde está el asteroide y el Spid
const ESCENA_MUNDO = "res://escenas/mundo.tscn"
const ESCENA_AUTH = "res://escenas/auth.tscn"
const ESCENA_PERFIL = "res://escenas/perfil.tscn"
@onready var boton_login: Button = $PanelPerfil/HBoxContainer/ButtonLogin
@onready var panel_perfil: PanelContainer = $PanelPerfil
@onready var boton_jugar: Button = $PanelMenu/ContenedorPrincipal/BotonJugar
@onready var fondo: TextureRect = $TextureRect
@onready var dropdown: PanelContainer = $ProfileDropdown
@onready var boton_ver_perfil: Button = $ProfileDropdown/Options/VerPerfil
@onready var boton_cerrar_sesion: Button = $ProfileDropdown/Options/CerrarSesion
@onready var boton_configuracion: Button = $PanelMenu/ContenedorPrincipal/BotonConfiguracion
var dropdown_abierto := false
var cargando_progreso := false
var boton_cargar_partida: Button
var dialogo_reinicio: ConfirmationDialog
var _panel_slots: Control
var _titulo_slots: Label
var _subtitulo_slots: Label
var _lista_slots: VBoxContainer
var _modo_slots: String = "cargar"

func _ready() -> void:
	boton_login.mouse_entered.connect(_animar_hover.bind(true))
	boton_login.mouse_exited.connect(_animar_hover.bind(false))
	boton_ver_perfil.mouse_entered.connect(_animar_opcion_hover.bind(boton_ver_perfil, true))
	boton_ver_perfil.mouse_exited.connect(_animar_opcion_hover.bind(boton_ver_perfil, false))
	boton_cerrar_sesion.mouse_entered.connect(_animar_opcion_hover.bind(boton_cerrar_sesion, true))
	boton_cerrar_sesion.mouse_exited.connect(_animar_opcion_hover.bind(boton_cerrar_sesion, false))
	boton_configuracion.pressed.connect(_on_boton_configuracion_pressed)
	ProgressService.progress_loaded.connect(_on_progress_loaded)
	ProgressService.progress_load_failed.connect(_on_progress_load_failed)
	_crear_controles_partida_local()
	_crear_panel_slots_inicio()
	actualizar_estado_autenticacion()


func _crear_controles_partida_local() -> void:
	var contenedor := $PanelMenu/ContenedorPrincipal
	boton_cargar_partida = Button.new()
	boton_cargar_partida.name = "BotonCargarPartida"
	boton_cargar_partida.text = "Cargar Partida"
	boton_cargar_partida.theme_type_variation = &"SecondaryButton"
	boton_cargar_partida.add_theme_color_override("font_color", Color(0.956863, 0.964706, 0.94902, 1))
	boton_cargar_partida.add_theme_color_override("font_outline_color", Color(0.12549, 0.156863, 0.2, 1))
	boton_cargar_partida.add_theme_constant_override("outline_size", 3)
	boton_cargar_partida.add_theme_font_size_override("font_size", 20)
	boton_cargar_partida.pressed.connect(_on_boton_cargar_partida_pressed)
	contenedor.add_child(boton_cargar_partida)
	contenedor.move_child(boton_cargar_partida, 1)

	dialogo_reinicio = ConfirmationDialog.new()
	dialogo_reinicio.title = "Confirmar Nueva Partida"
	dialogo_reinicio.dialog_text = "Las 3 ranuras locales ya tienen partidas guardadas. ¿Quieres sobrescribir la Ranura %d?" % ProgressService.get_active_slot()
	dialogo_reinicio.ok_button_text = "Sí, empezar de cero"
	dialogo_reinicio.cancel_button_text = "Cancelar"
	dialogo_reinicio.confirmed.connect(_confirmar_nueva_partida_local)
	add_child(dialogo_reinicio)


func _crear_panel_slots_inicio() -> void:
	_panel_slots = ColorRect.new()
	_panel_slots.name = "PanelSlotsInicio"
	(_panel_slots as ColorRect).color = Color(0.06, 0.09, 0.13, 0.72)
	_panel_slots.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel_slots.z_index = 50
	_panel_slots.hide()
	add_child(_panel_slots)

	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel_slots.add_child(centro)

	var tarjeta := PanelContainer.new()
	tarjeta.custom_minimum_size = Vector2(540, 0)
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
	tarjeta.add_theme_stylebox_override("panel", st)
	centro.add_child(tarjeta)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	tarjeta.add_child(vbox)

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

	var btn_volver := Button.new()
	btn_volver.text = "Volver"
	btn_volver.theme_type_variation = &"SecondaryButton"
	btn_volver.add_theme_font_size_override("font_size", 17)
	btn_volver.pressed.connect(func(): _panel_slots.hide())
	vbox.add_child(btn_volver)


func _abrir_panel_slots_inicio(modo: String) -> void:
	_modo_slots = modo
	if _titulo_slots != null:
		_titulo_slots.text = "CARGAR PARTIDA" if modo == "cargar" else "ELEGIR RANURA PARA NUEVA PARTIDA"
	if _subtitulo_slots != null:
		_subtitulo_slots.text = "Selecciona una partida guardada en este equipo." if modo == "cargar" else "Todas las ranuras tienen progreso. Elige cuál reemplazar o borra una."
	_renderizar_slots_inicio()
	if _panel_slots != null:
		_panel_slots.show()


func _renderizar_slots_inicio() -> void:
	if _lista_slots == null:
		return
	for child in _lista_slots.get_children():
		child.queue_free()

	for s in range(1, ProgressService.MAX_LOCAL_SLOTS + 1):
		var resumen: Dictionary = ProgressService.get_local_slot_summary(s)
		var existe: bool = bool(resumen.get("exists", false))

		var fila := PanelContainer.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Color("28303B")
		st.border_color = Color("6FAF78") if existe else Color("4D5766")
		st.set_border_width_all(2)
		st.set_corner_radius_all(12)
		st.content_margin_left = 14
		st.content_margin_right = 14
		st.content_margin_top = 10
		st.content_margin_bottom = 10
		fila.add_theme_stylebox_override("panel", st)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		fila.add_child(hbox)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 15)
		if existe:
			var fecha := str(resumen.get("saved_at", ""))
			var extra_fecha := " · " + fecha if not fecha.is_empty() else ""
			lbl.text = "Ranura %d · Sector %s · %d Min.%s" % [
				s,
				str(resumen.get("sector_label", "1×1")),
				int(resumen.get("minerals_ship", 0)),
				extra_fecha
			]
			lbl.add_theme_color_override("font_color", Color("F4F6F2"))
		else:
			lbl.text = "Ranura %d · Vacía" % s
			lbl.add_theme_color_override("font_color", Color("9AA3AF"))
		hbox.add_child(lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(110, 38)
		btn.text = "Cargar" if _modo_slots == "cargar" else ("Iniciar" if not existe else "Reemplazar")
		if _modo_slots == "cargar" and not existe:
			btn.disabled = true
		btn.pressed.connect(func():
			if _modo_slots == "cargar":
				if ProgressService.load_local_slot(s, false):
					_panel_slots.hide()
					_abrir_mundo()
			else:
				ProgressService.delete_local_slot(s)
				ProgressService.set_active_slot(s)
				MissionService.aplicar_progreso({})
				GestorSintaxis.aplicar_sintaxis_desbloqueada({})
				ProgressService.local_session_active = true
				_panel_slots.hide()
				_abrir_mundo()
		)
		hbox.add_child(btn)

		if existe:
			var btn_del := Button.new()
			btn_del.text = "Borrar"
			btn_del.custom_minimum_size = Vector2(82, 38)
			btn_del.pressed.connect(func():
				ProgressService.delete_local_slot(s)
				_renderizar_slots_inicio()
				actualizar_estado_autenticacion()
			)
			hbox.add_child(btn_del)

		_lista_slots.add_child(fila)


func actualizar_estado_autenticacion() -> void:
	cerrar_dropdown()
	if Supabase.is_authenticated():
		boton_login.text = "Perfil ▼"
		boton_jugar.text = "Continuar Partida"
		if boton_cargar_partida != null:
			boton_cargar_partida.show()
			boton_cargar_partida.disabled = false
			boton_cargar_partida.tooltip_text = "Cargar tu partida guardada en la nube"
	else:
		boton_login.text = "Iniciar Sesion"
		var hay_local: bool = ProgressService.has_any_local_progress()
		boton_jugar.text = "Nueva Partida"
		if boton_cargar_partida != null:
			boton_cargar_partida.show()
			boton_cargar_partida.disabled = not hay_local
			boton_cargar_partida.tooltip_text = "Elegir y cargar una de las 3 ranuras guardadas" if hay_local else "Aún no hay partidas guardadas en este equipo"

func _on_boton_login_pressed() -> void:
	if not Supabase.is_authenticated():
		get_tree().change_scene_to_file(ESCENA_AUTH)
		return
	if dropdown_abierto:
		cerrar_dropdown()
	else:
		abrir_dropdown()

func abrir_dropdown() -> void:
	dropdown_abierto = true
	dropdown.position = Vector2(
		panel_perfil.position.x,
		panel_perfil.position.y + panel_perfil.size.y + 12.0
	)
	dropdown.size.x = panel_perfil.size.x
	dropdown.visible = true
	dropdown.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(dropdown, "modulate:a", 1.0, 0.18)

func cerrar_dropdown() -> void:
	if not dropdown_abierto and not dropdown.visible:
		return
	dropdown_abierto = false
	var tween := create_tween()
	tween.tween_property(dropdown, "modulate:a", 0.0, 0.15)
	tween.chain().tween_callback(dropdown.hide)

func _animar_hover(entrando: bool) -> void:
	var tween := create_tween()
	tween.tween_property(boton_login, "scale", Vector2.ONE * (1.03 if entrando else 1.0), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _animar_opcion_hover(boton: Button, entrando: bool) -> void:
	var tween := create_tween()
	tween.tween_property(boton, "modulate", Color(1.12, 1.12, 1.12) if entrando else Color.WHITE, 0.14)

func _on_ver_perfil_pressed() -> void:
	cerrar_dropdown()
	get_tree().change_scene_to_file(ESCENA_PERFIL)

func _on_cerrar_sesion_pressed() -> void:
	cerrar_dropdown()
	Supabase.sign_out()
	actualizar_estado_autenticacion()

func _on_boton_jugar_pressed() -> void:
	if Supabase.is_authenticated():
		_continuar_partida_autenticada()
	else:
		_iniciar_partida_invitado()

func _iniciar_partida_invitado() -> void:
	var ranura_libre := ProgressService.get_first_empty_slot()
	if ranura_libre <= 0:
		_abrir_panel_slots_inicio("nueva")
		return
	ProgressService.clear_progress()
	ProgressService.set_active_slot(ranura_libre)
	MissionService.aplicar_progreso({})
	GestorSintaxis.aplicar_sintaxis_desbloqueada({})
	ProgressService.local_session_active = true
	_abrir_mundo()


func _on_boton_cargar_partida_pressed() -> void:
	if Supabase.is_authenticated():
		_continuar_partida_autenticada()
		return
	if ProgressService.has_any_local_progress():
		_abrir_panel_slots_inicio("cargar")


func _confirmar_nueva_partida_local() -> void:
	ProgressService.clear_local_save()
	MissionService.aplicar_progreso({})
	GestorSintaxis.aplicar_sintaxis_desbloqueada({})
	ProgressService.local_session_active = true
	_abrir_mundo()

func _continuar_partida_autenticada() -> void:
	if cargando_progreso:
		return
	cargando_progreso = true
	boton_jugar.disabled = true
	if not ProgressService.load_progress():
		cargando_progreso = false
		boton_jugar.disabled = false

func _on_progress_loaded(_progress: Dictionary) -> void:
	cargando_progreso = false
	boton_jugar.disabled = false
	_abrir_mundo()

func _on_progress_load_failed(message: String) -> void:
	cargando_progreso = false
	boton_jugar.disabled = false
	push_error("No se pudo cargar el progreso: " + message)

func _abrir_mundo() -> void:
	if ResourceLoader.exists(ESCENA_MUNDO):
		get_tree().change_scene_to_file(ESCENA_MUNDO)
	else:
		print("No se encontró la escena en la ruta: ", ESCENA_MUNDO)

# Se ejecuta al hacer clic en "Salir"
func _on_boton_salir_pressed() -> void:
	get_tree().quit()

func _on_boton_configuracion_pressed() -> void:
	var MenuConfiguracion = load("res://script/menu_configuracion.gd")
	var config_menu = MenuConfiguracion.new()
	add_child(config_menu)
	var contenedor = $PanelMenu/ContenedorPrincipal
	contenedor.hide()
	config_menu.tree_exited.connect(func():
		if not is_inside_tree():
			return
		contenedor.show()
		boton_configuracion.grab_focus()
	)
