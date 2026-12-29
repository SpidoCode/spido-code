extends VBoxContainer

const PrimaryButton = preload("res://script/primary_button.gd")

var selector: OptionButton
var selector_escala: OptionButton
var _modo_activo: Label
var _ultimo_modo_mostrado := -1


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	var titulo := Label.new()
	titulo.text = "PANTALLA"
	titulo.add_theme_font_size_override("font_size", 18)
	add_child(titulo)

	_modo_activo = Label.new()
	add_child(_modo_activo)

	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 12)
	add_child(fila)

	selector = OptionButton.new()
	selector.accessibility_name = "Modo de visualización"
	selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selector.add_item("Modo ventana", DisplayServer.WINDOW_MODE_WINDOWED)
	selector.add_item("Ventana maximizada", DisplayServer.WINDOW_MODE_MAXIMIZED)
	selector.add_item("Pantalla completa", DisplayServer.WINDOW_MODE_FULLSCREEN)
	fila.add_child(selector)

	var aplicar := PrimaryButton.new()
	aplicar.text = "APLICAR"
	aplicar.pressed.connect(_aplicar)
	fila.add_child(aplicar)
	_estilizar_selector.call_deferred(aplicar)

	var atajos := Label.new()
	atajos.text = "F11 o Alt+Enter · Alternar pantalla completa"
	atajos.add_theme_font_size_override("font_size", 13)
	add_child(atajos)

	var lbl_escala := Label.new()
	lbl_escala.text = "TAMAÑO DE TEXTO / UI"
	lbl_escala.add_theme_font_size_override("font_size", 16)
	add_child(lbl_escala)

	selector_escala = OptionButton.new()
	selector_escala.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selector_escala.add_item("Normal (100%)", 100)
	selector_escala.add_item("Grande (115%)", 115)
	selector_escala.add_item("Muy grande (130%)", 130)
	var escala_act_pct := int(round(DisplaySettings.escala_ui_activa() * 100.0))
	var idx_esc := selector_escala.get_item_index(escala_act_pct)
	if idx_esc >= 0:
		selector_escala.select(idx_esc)
	selector_escala.item_selected.connect(func(_idx: int):
		var pct := selector_escala.get_selected_id()
		DisplaySettings.aplicar_escala_ui(float(pct) / 100.0)
	)
	add_child(selector_escala)

	var solo_movil: bool = DisplaySettings.has_method("es_movil") and DisplaySettings.es_movil()
	titulo.visible = not solo_movil
	_modo_activo.visible = not solo_movil
	fila.visible = not solo_movil
	atajos.visible = not solo_movil

	if DisplaySettings.has_signal("modo_cambiado"):
		DisplaySettings.modo_cambiado.connect(_on_modo_cambiado)
	_sincronizar(DisplaySettings.modo_activo())


func _estilizar_selector(aplicar: Button) -> void:
	# Keep OptionButton in charge of the arrow, selection and keyboard input.
	selector.add_theme_stylebox_override("normal", aplicar.get_theme_stylebox("normal"))
	selector.add_theme_stylebox_override("disabled", aplicar.get_theme_stylebox("disabled"))
	selector.add_theme_font_override("font", aplicar.get_theme_font("font"))
	selector.add_theme_font_size_override("font_size", aplicar.get_theme_font_size("font_size"))
	selector.add_theme_constant_override("arrow_margin", 14)
	selector.add_theme_constant_override("modulate_arrow", 0)
	var flecha := Image.create(16, 9, false, Image.FORMAT_RGBA8)
	for paso in range(7):
		for grosor in range(3):
			flecha.set_pixel(1 + paso, paso + grosor, Color("#304E39"))
			flecha.set_pixel(14 - paso, paso + grosor, Color("#304E39"))
	selector.add_theme_icon_override("arrow", ImageTexture.create_from_image(flecha))
	PrimaryButton.apply(selector)
	if selector_escala != null:
		selector_escala.add_theme_stylebox_override("normal", aplicar.get_theme_stylebox("normal"))
		selector_escala.add_theme_stylebox_override("disabled", aplicar.get_theme_stylebox("disabled"))
		selector_escala.add_theme_font_override("font", aplicar.get_theme_font("font"))
		selector_escala.add_theme_font_size_override("font_size", aplicar.get_theme_font_size("font_size"))
		selector_escala.add_theme_constant_override("arrow_margin", 14)
		selector_escala.add_theme_constant_override("modulate_arrow", 0)
		selector_escala.add_theme_icon_override("arrow", ImageTexture.create_from_image(flecha))
		PrimaryButton.apply(selector_escala)

	var popup := selector.get_popup()
	var tema := Theme.new()
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("#303640")
	panel.border_color = Color("#596372")
	panel.set_border_width_all(2)
	panel.set_corner_radius_all(12)
	for lado in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		panel.set_content_margin(lado, 10)
	tema.set_stylebox("panel", "PopupMenu", panel)

	var hover := panel.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#40594A")
	hover.border_color = Color("#80BC87")
	hover.set_corner_radius_all(8)
	tema.set_stylebox("hover", "PopupMenu", hover)
	tema.set_font("font", "PopupMenu", selector.get_theme_font("font"))
	tema.set_font_size("font_size", "PopupMenu", selector.get_theme_font_size("font_size"))
	tema.set_color("font_color", "PopupMenu", Color.WHITE)
	tema.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	tema.set_constant("v_separation", "PopupMenu", 10)
	popup.theme = tema
	if selector_escala != null:
		selector_escala.get_popup().theme = tema

func _on_modo_cambiado(modo: DisplayServer.WindowMode) -> void:
	_ultimo_modo_mostrado = -1
	_sincronizar(modo)


func _sincronizar(modo_objetivo: int = -1) -> void:
	var modo: int = modo_objetivo if modo_objetivo >= 0 else DisplaySettings.modo_activo()
	if modo == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		modo = DisplayServer.WINDOW_MODE_FULLSCREEN
	if modo == _ultimo_modo_mostrado:
		return
	var indice := selector.get_item_index(modo)
	if indice >= 0:
		selector.select(indice)
		_modo_activo.text = "Modo activo: " + selector.get_item_text(indice)
	_ultimo_modo_mostrado = modo


func _aplicar() -> void:
	var seleccionado := selector.get_selected_id()
	if DisplaySettings.aplicar(seleccionado) != OK:
		_modo_activo.text = "No se pudo guardar la preferencia de pantalla."
		_ultimo_modo_mostrado = DisplaySettings.modo_activo()
	else:
		_ultimo_modo_mostrado = -1
		_sincronizar(seleccionado)
