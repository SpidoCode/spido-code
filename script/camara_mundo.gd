extends Camera3D

const DISTANCIA_MIN: float = 6.0
const DISTANCIA_MAX: float = 28.0
const ZOOM_PASO_RUEDA: float = 1.4
const VELOCIDAD_SUAVIZADO: float = 12.0
const LIMITE_PAN_X := Vector2(-10.0, 12.0)
const LIMITE_PAN_Z := Vector2(-10.0, 14.0)

var _foco_objetivo: Vector3 = Vector3(3.2852306, 0.0, 0.0)
var _foco_actual: Vector3 = Vector3.ZERO
var _distancia_objetivo: float = 13.06
var _distancia_actual: float = 13.06
var _direccion_camara: Vector3 = Vector3.ZERO

var _arrastrando_mouse: bool = false
var _toques_activos: Dictionary = {}
var _distancia_pinch_previa: float = 0.0
var _trauma: float = 0.0
var _shake_tiempo: float = 0.0
var shake_habilitado: bool = true


func _ready() -> void:
	# Conserva la orientación y el punto de mira iniciales definidos en mundo.tscn
	var forward := -global_transform.basis.z.normalized()
	_direccion_camara = -forward
	if absf(forward.y) > 0.05:
		var t_suelo := -global_position.y / forward.y
		_foco_objetivo = global_position + forward * maxf(2.0, t_suelo)
		_foco_objetivo.y = 0.0
	else:
		_foco_objetivo = Vector3(global_position.x, 0.0, 0.0)

	_foco_actual = _foco_objetivo
	_distancia_objetivo = clampf(global_position.distance_to(_foco_objetivo), DISTANCIA_MIN, DISTANCIA_MAX)
	_distancia_actual = _distancia_objetivo


func _process(delta: float) -> void:
	var factor := clampf(VELOCIDAD_SUAVIZADO * delta, 0.0, 1.0)
	_distancia_actual = lerpf(_distancia_actual, _distancia_objetivo, factor)
	_foco_actual = _foco_actual.lerp(_foco_objetivo, factor)
	global_position = _foco_actual + _direccion_camara * _distancia_actual
	if shake_habilitado and _trauma > 0.001:
		_trauma = maxf(0.0, _trauma - delta * 2.2)
		_shake_tiempo += delta * 42.0
		var fuerza := _trauma * _trauma * 0.28
		var offset_x := sin(_shake_tiempo * 1.13) * cos(_shake_tiempo * 0.47) * fuerza
		var offset_y := cos(_shake_tiempo * 1.37) * sin(_shake_tiempo * 0.61) * fuerza
		global_position += global_transform.basis.x * offset_x + global_transform.basis.y * offset_y


func sacudir(intensidad: float = 0.25) -> void:
	if not shake_habilitado:
		return
	_trauma = clampf(_trauma + clampf(intensidad, 0.0, 1.0), 0.0, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if _hay_ui_encima():
		_arrastrando_mouse = false
		return

	if event is InputEventMagnifyGesture:
		var factor_zoom := float(event.factor)
		if factor_zoom > 0.0:
			_distancia_objetivo = clampf(_distancia_objetivo / factor_zoom, DISTANCIA_MIN, DISTANCIA_MAX)
		get_viewport().set_input_as_handled()
		return

	if event is InputEventScreenTouch:
		if event.pressed:
			_toques_activos[event.index] = event.position
			if _toques_activos.size() == 2:
				_distancia_pinch_previa = _obtener_distancia_toques()
		else:
			_toques_activos.erase(event.index)
			_distancia_pinch_previa = 0.0
		return

	if event is InputEventScreenDrag:
		_toques_activos[event.index] = event.position
		if _toques_activos.size() == 2:
			var dist_actual := _obtener_distancia_toques()
			if _distancia_pinch_previa > 10.0 and dist_actual > 10.0:
				var ratio := _distancia_pinch_previa / dist_actual
				_distancia_objetivo = clampf(_distancia_objetivo * ratio, DISTANCIA_MIN, DISTANCIA_MAX)
			_distancia_pinch_previa = dist_actual
			get_viewport().set_input_as_handled()
		elif _toques_activos.size() == 1:
			_aplicar_paneo(event.relative)
			get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_distancia_objetivo = clampf(_distancia_objetivo - ZOOM_PASO_RUEDA, DISTANCIA_MIN, DISTANCIA_MAX)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_distancia_objetivo = clampf(_distancia_objetivo + ZOOM_PASO_RUEDA, DISTANCIA_MIN, DISTANCIA_MAX)
			get_viewport().set_input_as_handled()
		elif event.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_arrastrando_mouse = event.pressed
		return

	if event is InputEventMouseMotion and _arrastrando_mouse:
		_aplicar_paneo(event.relative)
		get_viewport().set_input_as_handled()


func _aplicar_paneo(relativo: Vector2) -> void:
	var sensibilidad := 0.014 * (_distancia_actual / 12.0)
	_foco_objetivo.x = clampf(_foco_objetivo.x - relativo.x * sensibilidad, LIMITE_PAN_X.x, LIMITE_PAN_X.y)
	_foco_objetivo.z = clampf(_foco_objetivo.z - relativo.y * sensibilidad, LIMITE_PAN_Z.x, LIMITE_PAN_Z.y)


func _obtener_distancia_toques() -> float:
	if _toques_activos.size() < 2:
		return 0.0
	var puntos := _toques_activos.values()
	return (puntos[0] as Vector2).distance_to(puntos[1] as Vector2)


func _hay_ui_encima() -> bool:
	var vp := get_viewport()
	if vp == null:
		return false
	if vp.gui_get_hovered_control() != null:
		return true
	var escena := get_tree().current_scene
	if escena == null:
		return false
	for nombre_modal in ["CanvasLayer/PanelTienda", "CanvasLayer/ArchivoADA", "CanvasLayer/PanelTutorial", "CanvasLayer/MenuPausa"]:
		var nodo := escena.get_node_or_null(nombre_modal) as CanvasItem
		if nodo != null and nodo.visible:
			return true
	return false
