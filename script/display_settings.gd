extends Node

signal modo_cambiado(modo: DisplayServer.WindowMode)
signal escala_cambiada(escala: float)

const CONFIG_PATH := "user://display_settings.cfg"
const DEFAULT_MODE := DisplayServer.WINDOW_MODE_MAXIMIZED
const MIN_WINDOW_SIZE := Vector2i(1280, 720)
const ESCALAS_VALIDAS := [1.0, 1.15, 1.30]

var _ultimo_modo_ventana: DisplayServer.WindowMode = DEFAULT_MODE
var _escala_ui: float = 1.0


func es_movil() -> bool:
	return OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not es_movil():
		_aplicar_minimo_ventana()
	var config := ConfigFile.new()
	if config.load(CONFIG_PATH) == OK:
		var esc: Variant = config.get_value("pantalla", "escala_ui", 1.0)
		if esc is float or esc is int:
			_escala_ui = clampf(float(esc), 1.0, 1.30)
		_aplicar_escala_servidor(_escala_ui)
		if es_movil():
			return
		var ultimo: Variant = config.get_value("pantalla", "ultimo_modo_ventana", DEFAULT_MODE)
		if _es_modo_ventana(ultimo):
			_ultimo_modo_ventana = ultimo
		var modo: Variant = config.get_value("pantalla", "modo", DEFAULT_MODE)
		if _es_modo_ventana(modo) or (modo is int and modo in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]):
			var modo_norm := _normalizar_modo(int(modo))
			if _es_modo_ventana(modo_norm):
				_ultimo_modo_ventana = modo_norm
			_aplicar_modo_servidor(modo_norm)
			return
	if not es_movil():
		_aplicar_modo_servidor(DEFAULT_MODE)


func _aplicar_minimo_ventana() -> void:
	var usable := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen()).size
	var min_w := mini(MIN_WINDOW_SIZE.x, maxi(800, usable.x))
	var min_h := mini(MIN_WINDOW_SIZE.y, maxi(500, usable.y))
	DisplayServer.window_set_min_size(Vector2i(min_w, min_h))


func escala_ui_activa() -> float:
	return _escala_ui


func _aplicar_escala_servidor(escala: float) -> void:
	if get_tree() != null and get_tree().root != null:
		get_tree().root.content_scale_factor = escala


func aplicar_escala_ui(escala: float) -> Error:
	_escala_ui = clampf(escala, 1.0, 1.30)
	_aplicar_escala_servidor(_escala_ui)
	var config := ConfigFile.new()
	config.load(CONFIG_PATH)
	config.set_value("pantalla", "escala_ui", _escala_ui)
	var err := config.save(CONFIG_PATH)
	escala_cambiada.emit(_escala_ui)
	return err


func _normalizar_modo(modo: int) -> DisplayServer.WindowMode:
	if modo == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		return DisplayServer.WINDOW_MODE_FULLSCREEN
	return modo as DisplayServer.WindowMode


func modo_activo() -> DisplayServer.WindowMode:
	return _normalizar_modo(DisplayServer.window_get_mode())


func _aplicar_modo_servidor(modo: DisplayServer.WindowMode) -> void:
	var win := get_window()
	if modo == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		if win != null:
			win.mode = Window.MODE_FULLSCREEN
		return

	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
	_aplicar_minimo_ventana()
	DisplayServer.window_set_mode(modo)
	if win != null:
		win.borderless = false
		win.mode = Window.MODE_MAXIMIZED if modo == DisplayServer.WINDOW_MODE_MAXIMIZED else Window.MODE_WINDOWED

	if modo == DisplayServer.WINDOW_MODE_WINDOWED:
		var pantalla_rect := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
		var tam_actual := DisplayServer.window_get_size()
		var ancho_obj := mini(1280, maxi(800, int(pantalla_rect.size.x * 0.8)))
		var alto_obj := mini(720, maxi(500, int(pantalla_rect.size.y * 0.8)))
		if tam_actual.x >= pantalla_rect.size.x or tam_actual.y >= pantalla_rect.size.y:
			var nuevo_tam := Vector2i(ancho_obj, alto_obj)
			DisplayServer.window_set_size(nuevo_tam)
			var pos_centrada := pantalla_rect.position + (pantalla_rect.size - nuevo_tam) / 2
			DisplayServer.window_set_position(pos_centrada)


func aplicar(modo: DisplayServer.WindowMode) -> Error:
	if es_movil():
		return OK
	var modo_dest := _normalizar_modo(modo)
	var anterior := modo_activo()
	if _es_modo_ventana(anterior):
		_ultimo_modo_ventana = anterior
	if _es_modo_ventana(modo_dest):
		_ultimo_modo_ventana = modo_dest
	elif modo_dest != DisplayServer.WINDOW_MODE_FULLSCREEN:
		return ERR_INVALID_PARAMETER

	_aplicar_modo_servidor(modo_dest)
	var config := ConfigFile.new()
	config.load(CONFIG_PATH)
	config.set_value("pantalla", "modo", modo_dest)
	config.set_value("pantalla", "ultimo_modo_ventana", _ultimo_modo_ventana)
	config.set_value("pantalla", "escala_ui", _escala_ui)
	var err := config.save(CONFIG_PATH)
	modo_cambiado.emit(modo_dest)
	return err


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	var atajo: bool = event.keycode == KEY_F11 or (
		event.keycode == KEY_ENTER and event.alt_pressed and not event.ctrl_pressed
		and not event.shift_pressed and not event.meta_pressed
	)
	if not atajo:
		return

	get_viewport().set_input_as_handled()
	if event.echo:
		return
	var destino: DisplayServer.WindowMode = _ultimo_modo_ventana if modo_activo() == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN
	if aplicar(destino) != OK:
		push_warning("No se pudo guardar la preferencia de pantalla.")


func _es_modo_ventana(modo: Variant) -> bool:
	return modo is int and modo in [DisplayServer.WINDOW_MODE_WINDOWED, DisplayServer.WINDOW_MODE_MAXIMIZED]
