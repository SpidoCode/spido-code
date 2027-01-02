extends CanvasLayer

const PrimaryButton = preload("res://script/primary_button.gd")

@onready var panel_codigo: Panel = $PanelCodigo
@onready var barra_codigo: Panel = $PanelCodigo/BarraTitulo
@onready var contenido_codigo: Control = $PanelCodigo/Contenido
@onready var boton_minimizar: Button = $PanelCodigo/BarraTitulo/BotonMinimizar
@onready var caja_codigo: CodeEdit = $PanelCodigo/Contenido/TextEdit
@onready var boton_ejecutar: Button = $PanelCodigo/Contenido/BarraControles/Button
@onready var boton_paso: Button = $PanelCodigo/Contenido/BarraControles/BotonPaso
@onready var boton_reset_base: Button = $PanelCodigo/Contenido/BarraControles/BotonResetBase
@onready var transmision_ada = $TransmisionADA
@onready var boton_sistema_ada: Button = $BotonSistemaADA
@onready var panel_mision: Panel = $PanelMision
@onready var label_mision: Label = $PanelMision/Nombre
@onready var label_objetivo_mision: Label = $PanelMision/Objetivo
@onready var label_estado_mision: Label = $PanelMision/Estado
@onready var label_titulo_mision: Label = get_node_or_null("PanelMision/Titulo")
@onready var barra_progreso_fase: ProgressBar = get_node_or_null("PanelMision/BarraProgresoFase")
@onready var label_progreso_fase: Label = get_node_or_null("PanelMision/LabelProgresoFase")
@onready var brujula: Control = get_node_or_null("Brujula")
@export var mi_spid : CharacterBody3D

const INFO_FASES := {
	0: {
		"nombre": "INDUCCIÓN BÁSICA",
		"subtitulo": "Controles y Minería",
		"progreso_pct": 0
	},
	1: {
		"nombre": "SECUENCIA LINEAL",
		"subtitulo": "Orden Estricto 1x3",
		"progreso_pct": 25
	},
	2: {
		"nombre": "BUCLE WHILE",
		"subtitulo": "Automatización y Cuotas",
		"progreso_pct": 50
	},
	3: {
		"nombre": "CONDICIONALES IF/ELSE",
		"subtitulo": "Sensores en Terreno",
		"progreso_pct": 75
	},
	5: {
		"nombre": "VARIABLES Y TELEMETRÍA",
		"subtitulo": "Datos y Dimensión",
		"progreso_pct": 100
	},
	6: {
		"nombre": "LISTAS Y RUTAS",
		"subtitulo": "Estructuras en 4×3",
		"progreso_pct": 100
	},
	7: {
		"nombre": "FUNCIONES MODULARES",
		"subtitulo": "Modularización en 4×4 y 5×4",
		"progreso_pct": 100
	},
	8: {
		"nombre": "BARRIDO 5×5",
		"subtitulo": "Protocolo Maestro",
		"progreso_pct": 100
	},
	9: {
		"nombre": "LOGÍSTICA 6×6",
		"subtitulo": "Economía de 3 Colores",
		"progreso_pct": 100
	},
	10: {
		"nombre": "REACTOR 8×8",
		"subtitulo": "Autonomía y Despegue",
		"progreso_pct": 100
	}
}

var fases_tutorial_mostradas: Array[int] = []
var ultima_fase_registrada: int = -1
var fase_tutorial_pendiente: int = -1

const COLOR_LINEA_ACTIVA: Color = Color(1.0, 1.0, 1.0, 0.40)
const COLOR_LINEA_ERROR: Color = Color(1.0, 0.25, 0.25, 0.45)
const COLOR_LINEA_NORMAL: Color = Color(0.0, 0.0, 0.0, 0.0)

var linea_actual_resaltada: int = -1

const ALTO_PANEL_CODIGO: float = 276.0
const ALTO_PANEL_MINIMIZADO: float = 60.0
const MARGEN_PANTALLA: float = 8.0
const TAMANO_MINIMO_PANEL: Vector2 = Vector2(420.0, 220.0)

var arrastrando_panel: bool = false
var offset_arrastre: Vector2 = Vector2.ZERO
var redimensionando_panel: bool = false
var esquina_redimension: Vector2 = Vector2.ZERO
var mouse_inicio_redimension: Vector2 = Vector2.ZERO
var posicion_inicio_redimension: Vector2 = Vector2.ZERO
var tamano_inicio_redimension: Vector2 = Vector2.ZERO
var alto_panel_expandido: float = ALTO_PANEL_CODIGO
var _ultima_altura_teclado_virtual: int = 0
var posicion_panel_mision: Vector2
var ada_visible_antes_tienda: bool = false
var ada_visible_antes_pestana: bool = false

# --- VARIABLES DE RECURSOS ---
var CAPACIDAD_SPID : int = 10
var CAPACIDAD_NAVE : int = 100
var multiplicador_refinado : float = 1.0

var hardware_niveles: Dictionary = {
	"drill_tier": 0,
	"drill_speed": 0,
	"move_speed": 0,
	"spid_capacity": 0,
	"ship_capacity": 0,
	"refinery_mult": 0,
	"reactor_salto": 0
}

const HARDWARE_CONFIG := {
	"drill_tier": {
		"item_id": "HW_DRILL_TIER",
		"titulo": "POTENCIA DE TALADRO",
		"valores": ["Verdes", "Verdes y Morados", "Verdes, Morados y Azules"],
		"costos": [25, 65],
		"costos_colores": [
			{"verde": 25},
			{"verde": 50, "morado": 15}
		],
		"desc": "Minerales compatibles: %s. Nv. 1 habilita Morados; Nv. 2 habilita Azules."
	},
	"drill_speed": {
		"item_id": "MINERIA_RAPIDA",
		"titulo": "VELOCIDAD DE TALADRO",
		"valores": [3.0, 2.4, 1.85, 1.35, 0.85, 0.45],
		"costos": [15, 40, 85, 170, 320],
		"costos_colores": [
			{"verde": 15},
			{"verde": 30, "morado": 10},
			{"verde": 60, "morado": 20, "azul": 5},
			{"verde": 115, "morado": 45, "azul": 15},
			{"verde": 210, "morado": 90, "azul": 35}
		],
		"desc": "Reduce el tiempo de extracción del taladro (actual: %.2fs)."
	},
	"move_speed": {
		"item_id": "HW_MOVE_SPEED",
		"titulo": "MOTORES DE TRACCIÓN",
		"valores": [0.40, 0.30, 0.22, 0.15, 0.10, 0.06],
		"costos": [20, 45, 90, 200, 450],
		"costos_colores": [
			{"verde": 20},
			{"verde": 30, "morado": 10},
			{"verde": 55, "morado": 22, "azul": 6},
			{"verde": 110, "morado": 50, "azul": 16},
			{"verde": 220, "morado": 100, "azul": 40}
		],
		"desc": "Aumenta la velocidad de desplazamiento de Spid (actual: %.2fs/casilla)."
	},
	"spid_capacity": {
		"item_id": "HW_SPID_CAP",
		"titulo": "TOLVA DE CARGA",
		"valores": [10, 20, 35, 60, 100, 200],
		"costos": [25, 60, 130, 280, 600],
		"costos_colores": [
			{"verde": 25},
			{"verde": 40, "morado": 14},
			{"verde": 75, "morado": 30, "azul": 10},
			{"verde": 140, "morado": 65, "azul": 22},
			{"verde": 280, "morado": 130, "azul": 50}
		],
		"desc": "Amplía la capacidad de carga de Spid para rutas largas (actual: %d)."
	},
	"ship_capacity": {
		"item_id": "HW_SHIP_CAP",
		"titulo": "BODEGA DE LA NAVE",
		"valores": [100, 250, 600, 1500, 4000, 10000],
		"costos": [30, 80, 180, 400, 900],
		"costos_colores": [
			{"verde": 30},
			{"verde": 50, "morado": 18},
			{"verde": 100, "morado": 40, "azul": 15},
			{"verde": 200, "morado": 90, "azul": 35},
			{"verde": 400, "morado": 180, "azul": 75}
		],
		"desc": "Amplía la capacidad máxima por cada color de mineral en la nave (actual: %d c/u)."
	},
	"refinery_mult": {
		"item_id": "HW_REFINERY",
		"titulo": "REFINADOR CUÁNTICO",
		"valores": [1.0, 1.25, 1.5, 2.0, 2.5, 3.0],
		"costos": [40, 100, 220, 500, 1100],
		"costos_colores": [
			{"verde": 30, "morado": 10},
			{"verde": 60, "morado": 25, "azul": 6},
			{"verde": 120, "morado": 55, "azul": 18},
			{"verde": 250, "morado": 110, "azul": 45},
			{"verde": 500, "morado": 220, "azul": 95}
		],
		"desc": "Multiplica los cristales obtenidos al transferir minerales a la nave (actual: %.2fx)."
	}
}

var minerales_nave : int = 0
var minerales_spid : int = 0
var tolva_colores: Dictionary = {"verde": 0, "morado": 0, "azul": 0}
var nave_colores: Dictionary = {"verde": 0, "morado": 0, "azul": 0}
var _codice_mostrado_por_id: Dictionary = {}

# --- REFERENCIAS A LOS CONTADORES VISUALES ---
@export var label_nave : Label
@export var label_spid : Label

# Mejoras
@onready var panel_tienda = $PanelTienda
@onready var boton_tienda = $ContenedorTienda/BotonTienda
@onready var panel_archivo = $ArchivoADA
@onready var boton_archivo = $ContenedorTienda/BotonArchivo
@onready var panel_tutorial = get_node_or_null("PanelTutorial")
@onready var boton_tutorial = get_node_or_null("ContenedorTienda/BotonTutorial")
@onready var boton_fases: Button = get_node_or_null("ContenedorTienda/BotonFases")
var panel_mision_visible: bool = true
var tween_panel_mision: Tween
@onready var modal_tienda: PanelContainer = get_node_or_null("PanelTienda/ModalTienda")
@onready var label_saldo_tienda: Label = get_node_or_null("PanelTienda/ModalTienda/VBox/HBoxSubHeader/LabelSaldoTienda")
@onready var btn_cerrar_tienda: Button = get_node_or_null("PanelTienda/ModalTienda/VBox/HBoxHeader/BtnCerrarTienda")
@onready var grid_mejoras: GridContainer = get_node_or_null("PanelTienda/ModalTienda/VBox/ScrollMejoras/GridMejoras")

@onready var boton_while: Button = get_node_or_null("PanelTienda/LienzoArbol/ButtonWhile")
@onready var boton_for: Button = get_node_or_null("PanelTienda/LienzoArbol/ButtonFor")
@onready var boton_if: Button = get_node_or_null("PanelTienda/LienzoArbol/ButtonIf")
@onready var boton_variables: Button = get_node_or_null("PanelTienda/LienzoArbol/ButtonVariables")
@onready var boton_telemetria: Button = get_node_or_null("PanelTienda/LienzoArbol/ButtonTelemetria")
@onready var boton_sector_4x3: Button = get_node_or_null("PanelTienda/LienzoArbol/ButtonSector4x3")
@onready var boton_sector_4x4: Button = get_node_or_null("PanelTienda/LienzoArbol/ButtonSector4x4")
@onready var boton_sector_5x4: Button = get_node_or_null("PanelTienda/LienzoArbol/ButtonSector5x4")
@onready var boton_sector_5x5: Button = get_node_or_null("PanelTienda/LienzoArbol/ButtonSector5x5")
@onready var boton_protocolo_maestro: Button = get_node_or_null("PanelTienda/LienzoArbol/ButtonProtocoloMaestro")
@onready var boton_expansion: Button = get_node_or_null("PanelTienda/LienzoArbol/ButtonExpansion1")
@onready var boton_expansion_2: Button = get_node_or_null("PanelTienda/LienzoArbol/ButtonExpansion2")
@onready var boton_expansion_3: Button = get_node_or_null("PanelTienda/LienzoArbol/ButtonExpansion3")
@onready var boton_mineria: Button = get_node_or_null("PanelTienda/LienzoArbol/ButtonMineria")

@onready var linea_prog_1: Line2D = get_node_or_null("PanelTienda/LienzoArbol/LineaProg1")
@onready var linea_prog_2: Line2D = get_node_or_null("PanelTienda/LienzoArbol/LineaProg2")
@onready var linea_prog_3: Line2D = get_node_or_null("PanelTienda/LienzoArbol/LineaProg3")
@onready var linea_prog_4: Line2D = get_node_or_null("PanelTienda/LienzoArbol/LineaProg4")
@onready var linea_terr_1: Line2D = get_node_or_null("PanelTienda/LienzoArbol/LineaTerr1")
@onready var linea_terr_2: Line2D = get_node_or_null("PanelTienda/LienzoArbol/LineaTerr2")
@onready var linea_terr_3: Line2D = get_node_or_null("PanelTienda/LienzoArbol/LineaTerr3")
@onready var linea_hard_1: Line2D = get_node_or_null("PanelTienda/LienzoArbol/LineaHard1")

const TiendaLayoutScript = preload("res://script/tienda_layout.gd")

var mineria_rapida_desbloqueada: bool = false
var _interfaz_inicializada: bool = false
var _conservar_aviso_senales: bool = false
var _tienda_tab_actual: String = "Terreno"
var _tienda_item_seleccionado: String = "EXPANSION_1"
var boton_pausa: Button
var panel_indicador_guardado: PanelContainer
var label_indicador_guardado: Label
var _tween_indicador_guardado: Tween
var _ultimo_indicador_guardado_msec: int = 0

const PRECIOS = {
	"while": 15,
	"for": 10,
	"mapa": 1,
	"casillas_extra": 10,
	"mapa_3x3": 10,
	"sector_3x3": 10,
	"sector_4x3": 15,
	"sector_4x4": 20,
	"sector_5x4": 25,
	"sector_5x5": 30,
	"sector_6x6": 120,
	"sector_8x8": 350,
	"protocolo_maestro": 35,
	"if": 10,
	"telemetria": 10,
	"mineria_rapida": 15
}

const PRECIOS_COLOR := {
	"mapa": {"verde": 1},
	"casillas_extra": {"verde": 10},
	"mapa_3x3": {"verde": 18},
	"sector_3x3": {"verde": 25, "morado": 8},
	"telemetria": {"verde": 35, "morado": 12},
	"sector_4x3": {"verde": 50, "morado": 18},
	"sector_4x4": {"verde": 75, "morado": 28, "azul": 8},
	"sector_5x4": {"verde": 110, "morado": 45, "azul": 14},
	"sector_5x5": {"verde": 160, "morado": 70, "azul": 22},
	"protocolo_maestro": {"verde": 220, "morado": 95, "azul": 35},
	"sector_6x5": {"verde": 230, "morado": 100, "azul": 35},
	"sector_6x6": {"verde": 320, "morado": 140, "azul": 55},
	"sector_6x7": {"verde": 430, "morado": 190, "azul": 80},
	"sector_7x7": {"verde": 560, "morado": 250, "azul": 110},
	"sector_8x7": {"verde": 700, "morado": 320, "azul": 145},
	"sector_8x8": {"verde": 850, "morado": 390, "azul": 185},
	"reactor_salto": {"verde": 1100, "morado": 500, "azul": 240}
}

func _ready() -> void:
	_estandarizar_botones_cerrar()
	barra_codigo.gui_input.connect(_on_barra_codigo_gui_input)
	caja_codigo.code_completion_enabled = true
	caja_codigo.code_completion_prefixes = PackedStringArray(["."])
	caja_codigo.code_completion_requested.connect(_on_code_completion_requested)
	caja_codigo.text_changed.connect(_on_codigo_text_changed)
	_timer_guardado_codigo = Timer.new()
	_timer_guardado_codigo.one_shot = true
	_timer_guardado_codigo.wait_time = 0.6
	_timer_guardado_codigo.timeout.connect(_solicitar_guardado_codigo)
	add_child(_timer_guardado_codigo)
	if Supabase.is_authenticated() or ProgressService.has_local_session():
		var codigo_previo := ProgressService.load_local_code()
		if not codigo_previo.is_empty():
			caja_codigo.text = codigo_previo
	$PanelCodigo/EsquinaSuperiorIzquierda.gui_input.connect(_on_esquina_codigo_gui_input.bind(Vector2(-1, -1)))
	$PanelCodigo/EsquinaSuperiorDerecha.gui_input.connect(_on_esquina_codigo_gui_input.bind(Vector2(1, -1)))
	$PanelCodigo/EsquinaInferiorIzquierda.gui_input.connect(_on_esquina_codigo_gui_input.bind(Vector2(-1, 1)))
	$PanelCodigo/EsquinaInferiorDerecha.gui_input.connect(_on_esquina_codigo_gui_input.bind(Vector2(1, 1)))
	CodeExecutor.linea_iniciada.connect(_on_linea_iniciada)
	CodeExecutor.linea_finalizada.connect(_on_linea_finalizada)
	CodeExecutor.paso_esperando.connect(_on_paso_esperando)
	CodeExecutor.error_detectado.connect(_on_error_detectado)
	CodeExecutor.ejecucion_finalizada.connect(_on_ejecucion_finalizada)
	CodeExecutor.progreso_actualizado.connect(_on_progreso_ejecucion)
	MissionService.objetivo_actualizado.connect(_on_objetivo_actualizado)
	MissionService.mision_completada.connect(_on_mision_completada)
	MissionService.conocimiento_desbloqueado.connect(_on_conocimiento_desbloqueado)
	if MissionService.has_signal("campana_finalizada") and not MissionService.campana_finalizada.is_connected(_on_campana_finalizada):
		MissionService.campana_finalizada.connect(_on_campana_finalizada)
	actualizar_panel_mision()
	var misiones_completas: Array = MissionService.get_completed_missions()
	var mundo_node := get_parent()
	if mundo_node != null and mundo_node.has_method("get_map_tier"):
		if ("comprar_sector_4x3" in misiones_completas or "patrulla_lista" in misiones_completas or "barrido_listas_autonomo" in misiones_completas or GestorSintaxis.esta_desbloqueada("listas")):
			if mundo_node.get_map_tier() < 4:
				mundo_node.aplicar_progreso_mapa(4)
		elif ("comprar_mapa_3x3" in misiones_completas or "comprar_sector_3x3" in misiones_completas or "comprar_telemetria" in misiones_completas or "telemetria_dinamica" in misiones_completas):
			if mundo_node.get_map_tier() < 3:
				mundo_node.aplicar_progreso_mapa(3)
	if "recolectar_primer_mineral" in misiones_completas and 0 not in fases_tutorial_mostradas:
		fases_tutorial_mostradas.append(0)
	if "ruta_calibracion" in misiones_completas and 1 not in fases_tutorial_mostradas:
		fases_tutorial_mostradas.append(1)
	ultima_fase_registrada = _obtener_fase_actual()
	posicion_panel_mision = panel_mision.position
	get_viewport().size_changed.connect(_mantener_panel_en_pantalla)
	if DisplaySettings != null and DisplaySettings.has_signal("escala_cambiada"):
		DisplaySettings.escala_cambiada.connect(func(_esc: float): _mantener_panel_en_pantalla.call_deferred())
	_mantener_panel_en_pantalla.call_deferred()
	

	# Oculta el árbol apenas arranca el juego
	if panel_tienda != null:
		panel_tienda.hide()
	
	# Actualizamos los textos al iniciar
	actualizar_contadores()
	actualizar_mejoras_visual()
	# Conectamos la señal dspid a una nueva función de la interfaz
	if mi_spid != null:
		if mi_spid.has_signal("mineral_recolectado_detalle"):
			mi_spid.mineral_recolectado_detalle.connect(_sumar_mineral_color)
		else:
			mi_spid.mineral_recolectado.connect(_sumar_minerales_spid)
		if mi_spid.has_signal("minado_bloqueado_taladro"):
			mi_spid.minado_bloqueado_taladro.connect(_on_minado_bloqueado_taladro)
	if panel_archivo != null:
		panel_archivo.cerrado.connect(_on_archivo_cerrado)
	if panel_tutorial != null:
		panel_tutorial.cerrado.connect(_on_tutorial_cerrado)
	if boton_tutorial != null and not boton_tutorial.pressed.is_connected(_on_boton_tutorial_pressed):
		boton_tutorial.pressed.connect(_on_boton_tutorial_pressed)
	if boton_fases != null:
		boton_fases.text = "FASES  ▲"
		if not boton_fases.pressed.is_connected(_on_boton_fases_pressed):
			boton_fases.pressed.connect(_on_boton_fases_pressed)
	if btn_cerrar_tienda != null and not btn_cerrar_tienda.pressed.is_connected(_on_boton_cerrar_pressed):
		btn_cerrar_tienda.pressed.connect(_on_boton_cerrar_pressed)
	if (
		transmision_ada != null
		and MissionService.objective_id == "recolectar_primer_mineral"
		and MissionService.completed_missions.is_empty()
	):
		transmision_ada.bloquear_mensajes()
	call_deferred("_verificar_tutorial_inicio")
	if boton_variables != null and not boton_variables.pressed.is_connected(_on_button_variables_pressed):
		boton_variables.pressed.connect(_on_button_variables_pressed)
	if boton_telemetria != null and not boton_telemetria.pressed.is_connected(_on_button_telemetria_pressed):
		boton_telemetria.pressed.connect(_on_button_telemetria_pressed)
	if boton_sector_4x3 != null and not boton_sector_4x3.pressed.is_connected(_on_button_sector_4x3_pressed):
		boton_sector_4x3.pressed.connect(_on_button_sector_4x3_pressed)
	if boton_sector_4x4 != null and not boton_sector_4x4.pressed.is_connected(_on_button_sector_4x4_pressed):
		boton_sector_4x4.pressed.connect(_on_button_sector_4x4_pressed)
	if boton_sector_5x4 != null and not boton_sector_5x4.pressed.is_connected(_on_button_sector_5x4_pressed):
		boton_sector_5x4.pressed.connect(_on_button_sector_5x4_pressed)
	if boton_sector_5x5 != null and not boton_sector_5x5.pressed.is_connected(_on_button_sector_5x5_pressed):
		boton_sector_5x5.pressed.connect(_on_button_sector_5x5_pressed)
	if boton_protocolo_maestro != null and not boton_protocolo_maestro.pressed.is_connected(_on_button_protocolo_maestro_pressed):
		boton_protocolo_maestro.pressed.connect(_on_button_protocolo_maestro_pressed)
	_inicializar_menu_pausa()
	_inicializar_indicador_guardado()
	if ProgressService != null and not ProgressService.progress_saved.is_connected(_on_progress_saved_indicador):
		ProgressService.progress_saved.connect(_on_progress_saved_indicador)
	_marcar_interfaz_inicializada()


func _estandarizar_botones_cerrar() -> void:
	var botones: Array[Button] = []
	var cerrar_tienda: Button = btn_cerrar_tienda if btn_cerrar_tienda != null else (get_node_or_null("PanelTienda/ModalTienda/VBox/HBoxHeader/BtnCerrarTienda") as Button)
	if cerrar_tienda == null:
		cerrar_tienda = get_node_or_null("PanelTienda/LienzoArbol/BotonCerrar") as Button
	var cerrar_archivo := get_node_or_null("ArchivoADA/Centro/PanelPrincipal/VBox/Cabecera/BotonCerrar") as Button
	var cerrar_guia := get_node_or_null("PanelTutorial/Centro/PanelPrincipal/VBox/Cabecera/BotonCerrar") as Button
	for boton in [cerrar_tienda, cerrar_archivo, cerrar_guia]:
		if boton != null:
			botones.append(boton)
	for boton in botones:
		boton.custom_minimum_size = Vector2(110, 44)
		boton.add_theme_font_size_override("font_size", 15)
		boton.add_theme_color_override("font_color", Color("F4F6F2"))
		boton.add_theme_color_override("font_hover_color", Color("F4F6F2"))
		boton.add_theme_color_override("font_pressed_color", Color("F4F6F2"))
		boton.add_theme_color_override("font_outline_color", Color("111720"))
		boton.add_theme_constant_override("outline_size", 3)
		boton.add_theme_stylebox_override("normal", _estilo_boton_cerrar(Color("8BCB91"), Color("6FAF78"), 6))
		PrimaryButton.apply(boton)


func _estilo_boton_cerrar(fondo: Color, borde: Color, desplazamiento: int) -> StyleBoxFlat:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = fondo
	estilo.border_color = borde
	estilo.set_border_width_all(3)
	estilo.set_corner_radius_all(14)
	estilo.shadow_color = Color("111720")
	estilo.shadow_size = 4
	estilo.shadow_offset = Vector2(0, desplazamiento)
	estilo.content_margin_left = 14
	estilo.content_margin_right = 14
	return estilo


func _estilo_boton_tienda_item(fondo: Color, borde: Color, relieve: int = 5) -> StyleBoxFlat:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = fondo
	estilo.border_color = borde
	estilo.border_width_left = 2
	estilo.border_width_top = 2
	estilo.border_width_right = 2
	estilo.border_width_bottom = relieve
	estilo.set_corner_radius_all(12)
	estilo.shadow_color = Color("111720")
	estilo.shadow_size = 3
	estilo.shadow_offset = Vector2(0, relieve)
	estilo.content_margin_left = 10
	estilo.content_margin_right = 10
	estilo.content_margin_top = 6
	estilo.content_margin_bottom = 6
	return estilo


var _timer_guardado_codigo: Timer


func _on_codigo_text_changed() -> void:
	if _timer_guardado_codigo != null and (Supabase.is_authenticated() or ProgressService.has_local_session()):
		_timer_guardado_codigo.start()
	# Abre sugerencias automáticamente después de escribir un punto.
	var linea := caja_codigo.get_line(caja_codigo.get_caret_line())
	var columna := caja_codigo.get_caret_column()
	var texto_hasta_cursor := linea.substr(0, columna)
	if texto_hasta_cursor.rfind("spid.") >= 0:
		caja_codigo.call_deferred("request_code_completion", true)


func _on_code_completion_requested() -> void:
	var linea := caja_codigo.get_line(caja_codigo.get_caret_line())
	var texto_hasta_cursor := linea.substr(0, caja_codigo.get_caret_column())
	var inicio_spid := texto_hasta_cursor.rfind("spid.")
	if inicio_spid < 0:
		return
	var filtro := texto_hasta_cursor.substr(inicio_spid + 6).to_lower()
	if filtro.contains(" ") or filtro.contains("("):
		return

	var opciones := [
		["\u200bspid.minar()", "minar()", "Extraer mineral", Color(0.35, 1, 0.38, 1)],
		["\u200bspid.transferir()", "transferir()", "Transferir minerales", Color(0.35, 1, 0.38, 1)],
		["\u200cspid.norte()", "norte()", "Mover al norte", Color(0.18, 0.86, 1, 1)],
		["\u200cspid.sur()", "sur()", "Mover al sur", Color(0.18, 0.86, 1, 1)],
		["\u200cspid.este()", "este()", "Mover al este", Color(0.18, 0.86, 1, 1)],
		["\u200cspid.oeste()", "oeste()", "Mover al oeste", Color(0.18, 0.86, 1, 1)],
		["\u200cspid.mover()", "mover()", "Mover en dirección dinámica", Color(0.18, 0.86, 1, 1)],
		["\u200dspid.hay_mineral()", "hay_mineral()", "Consultar sensor de mineral", Color(1, 0.35, 0.85, 1)],
		["\u200dspid.puede_minar()", "puede_minar()", "Verificar si el taladro soporta el mineral", Color(1, 0.35, 0.85, 1)],
		["\u200dspid.tipo_mineral()", "tipo_mineral()", "Consultar color del mineral actual", Color(1, 0.35, 0.85, 1)],
		["\u200dspid.valor_mineral()", "valor_mineral()", "Consultar rendimiento del mineral actual", Color(1, 0.35, 0.85, 1)],
		["\u200dspid.tiene_espacio()", "tiene_espacio()", "Consultar capacidad libre en tolva", Color(1, 0.35, 0.85, 1)],
		["\u200dspid.en_base()", "en_base()", "Verificar si Spid está en la base (0,0)", Color(1, 0.35, 0.85, 1)],
		["\u200dspid.minerales_en_nave()", "minerales_en_nave()", "Consultar minerales totales en la nave", Color(1, 0.35, 0.85, 1)],
		["\u200dspid.verdes_en_nave()", "verdes_en_nave()", "Consultar cristales verdes en la nave", Color(0.35, 1, 0.55, 1)],
		["\u200dspid.morados_en_nave()", "morados_en_nave()", "Consultar cristales morados en la nave", Color(0.75, 0.45, 1, 1)],
		["\u200dspid.azules_en_nave()", "azules_en_nave()", "Consultar cristales azules en la nave", Color(0.35, 0.72, 1, 1)],
		["\u200dspid.minerales_en_spid()", "minerales_en_spid()", "Consultar minerales cargados en Spid", Color(1, 0.35, 0.85, 1)],
		["\u200dspid.tamano_mundo()", "tamano_mundo()", "Consultar dimensión del sector", Color(1, 0.35, 0.85, 1)],
		["\u200dspid.pos_x()", "pos_x()", "Consultar coordenada X actual", Color(1, 0.72, 0.35, 1)],
		["\u200dspid.pos_y()", "pos_y()", "Consultar coordenada Y actual", Color(1, 0.72, 0.35, 1)]
	]

	for opcion in opciones:
		if not str(opcion[1]).to_lower().begins_with(filtro):
			continue
		caja_codigo.add_code_completion_option(
			CodeEdit.KIND_FUNCTION,
			opcion[0],
			opcion[1],
			opcion[3],
			null,
			opcion[2]
		)
	caja_codigo.update_code_completion_options(true)


func _marcar_interfaz_inicializada() -> void:
	await get_tree().create_timer(1.0).timeout
	_interfaz_inicializada = true


func _on_boton_fases_pressed() -> void:
	establecer_panel_mision_abierto(not panel_mision_visible)


func establecer_panel_mision_abierto(abierto: bool) -> void:
	panel_mision_visible = abierto
	if boton_fases != null:
		boton_fases.text = "FASES  ▲"
	if panel_mision == null:
		return
	if tween_panel_mision != null and tween_panel_mision.is_valid():
		tween_panel_mision.kill()
	tween_panel_mision = create_tween().set_parallel(true)
	tween_panel_mision.set_trans(Tween.TRANS_QUAD)
	if abierto:
		panel_mision.show()
		tween_panel_mision.set_ease(Tween.EASE_OUT)
		tween_panel_mision.tween_property(panel_mision, "position", posicion_panel_mision, 0.28)
		tween_panel_mision.tween_property(panel_mision, "modulate:a", 1.0, 0.22)
	else:
		tween_panel_mision.set_ease(Tween.EASE_IN)
		tween_panel_mision.tween_property(panel_mision, "position", posicion_panel_mision + Vector2(-25.0, 0.0), 0.25)
		tween_panel_mision.tween_property(panel_mision, "modulate:a", 0.0, 0.20)
		tween_panel_mision.finished.connect(func():
			if not panel_mision_visible and panel_mision != null:
				panel_mision.hide()
		)


func _on_boton_tienda_pressed() -> void:
	actualizar_mejoras_visual()
	ada_visible_antes_tienda = transmision_ada != null and transmision_ada.panel.visible
	if transmision_ada != null and ada_visible_antes_tienda:
		transmision_ada.ocultar()
	panel_tienda.show()
	boton_sistema_ada.hide()
	boton_tienda.hide()
	if boton_archivo != null:
		boton_archivo.hide()
	if boton_tutorial != null:
		boton_tutorial.hide()
	if boton_fases != null:
		boton_fases.hide()
	if boton_pausa != null:
		boton_pausa.hide()
	if panel_codigo != null:
		panel_codigo.hide()
	if brujula != null:
		brujula.hide()


func _on_boton_archivo_pressed() -> void:
	if panel_archivo != null:
		ada_visible_antes_pestana = transmision_ada != null and transmision_ada.panel.visible
		if transmision_ada != null and ada_visible_antes_pestana:
			transmision_ada.ocultar()
		panel_archivo.abrir()
		boton_sistema_ada.hide()
		boton_tienda.hide()
		if boton_archivo != null:
			boton_archivo.hide()
		if boton_tutorial != null:
			boton_tutorial.hide()
		if boton_fases != null:
			boton_fases.hide()
		if boton_pausa != null:
			boton_pausa.hide()
		if panel_codigo != null:
			panel_codigo.hide()
		if brujula != null:
			brujula.hide()


func _on_archivo_cerrado() -> void:
	boton_tienda.show()
	boton_sistema_ada.show()
	if transmision_ada != null and ada_visible_antes_pestana:
		transmision_ada.establecer_panel_abierto(true)
	ada_visible_antes_pestana = false
	if boton_archivo != null:
		boton_archivo.show()
	if boton_tutorial != null:
		boton_tutorial.show()
	if boton_fases != null:
		boton_fases.show()
	if boton_pausa != null:
		boton_pausa.show()
	if panel_codigo != null:
		panel_codigo.show()
	if brujula != null:
		brujula.show()
	if fase_tutorial_pendiente != -1:
		var f := fase_tutorial_pendiente
		fase_tutorial_pendiente = -1
		_verificar_y_mostrar_tutorial_fase(f)


func _input(event: InputEvent) -> void:
	if redimensionando_panel:
		if event is InputEventMouseMotion:
			_redimensionar_panel_codigo(get_viewport().get_mouse_position())
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			redimensionando_panel = false

	if arrastrando_panel:
		if event is InputEventMouseMotion:
			_mover_panel_codigo(get_viewport().get_mouse_position() - offset_arrastre)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			arrastrando_panel = false

	if event is InputEventKey and event.pressed and not event.echo:
		if event.ctrl_pressed and event.keycode == KEY_ENTER:
			get_viewport().set_input_as_handled()
			_on_button_pressed()
		elif event.keycode == KEY_F10:
			get_viewport().set_input_as_handled()
			_on_boton_paso_pressed()


func _on_barra_codigo_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		arrastrando_panel = event.pressed
		if arrastrando_panel:
			offset_arrastre = get_viewport().get_mouse_position() - panel_codigo.position
		barra_codigo.accept_event()


func _on_esquina_codigo_gui_input(event: InputEvent, esquina: Vector2) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		redimensionando_panel = event.pressed
		if redimensionando_panel:
			arrastrando_panel = false
			esquina_redimension = esquina
			mouse_inicio_redimension = get_viewport().get_mouse_position()
			posicion_inicio_redimension = panel_codigo.position
			tamano_inicio_redimension = panel_codigo.size
		get_viewport().set_input_as_handled()


func _redimensionar_panel_codigo(mouse_actual: Vector2) -> void:
	var delta: Vector2 = mouse_actual - mouse_inicio_redimension
	var nueva_posicion: Vector2 = posicion_inicio_redimension
	var nuevo_tamano: Vector2 = tamano_inicio_redimension
	var pantalla: Vector2 = get_viewport().get_visible_rect().size

	if esquina_redimension.x > 0:
		nuevo_tamano.x = clampf(tamano_inicio_redimension.x + delta.x, TAMANO_MINIMO_PANEL.x, pantalla.x - posicion_inicio_redimension.x - MARGEN_PANTALLA)
	else:
		nuevo_tamano.x = clampf(tamano_inicio_redimension.x - delta.x, TAMANO_MINIMO_PANEL.x, posicion_inicio_redimension.x + tamano_inicio_redimension.x - MARGEN_PANTALLA)
		nueva_posicion.x = posicion_inicio_redimension.x + tamano_inicio_redimension.x - nuevo_tamano.x

	if esquina_redimension.y > 0:
		nuevo_tamano.y = clampf(tamano_inicio_redimension.y + delta.y, TAMANO_MINIMO_PANEL.y, pantalla.y - posicion_inicio_redimension.y - MARGEN_PANTALLA)
	else:
		nuevo_tamano.y = clampf(tamano_inicio_redimension.y - delta.y, TAMANO_MINIMO_PANEL.y, posicion_inicio_redimension.y + tamano_inicio_redimension.y - MARGEN_PANTALLA)
		nueva_posicion.y = posicion_inicio_redimension.y + tamano_inicio_redimension.y - nuevo_tamano.y

	panel_codigo.position = nueva_posicion
	panel_codigo.size = nuevo_tamano


func _mover_panel_codigo(nueva_posicion: Vector2) -> void:
	var pantalla: Vector2 = get_viewport().get_visible_rect().size
	var limite: Vector2 = Vector2(
		maxf(MARGEN_PANTALLA, pantalla.x - panel_codigo.size.x - MARGEN_PANTALLA),
		maxf(MARGEN_PANTALLA, pantalla.y - panel_codigo.size.y - MARGEN_PANTALLA)
	)
	panel_codigo.position = nueva_posicion.clamp(
		Vector2(MARGEN_PANTALLA, MARGEN_PANTALLA),
		limite
	)


func _process(_delta: float) -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		return
	var alt_teclado := DisplayServer.virtual_keyboard_get_height()
	if alt_teclado == _ultima_altura_teclado_virtual:
		return
	_ultima_altura_teclado_virtual = alt_teclado
	if panel_codigo == null or get_viewport() == null:
		return
	if alt_teclado > 0 and caja_codigo != null and caja_codigo.has_focus():
		var pantalla := get_viewport().get_visible_rect().size
		var escala_vp := float(DisplayServer.window_get_size().y) / maxf(1.0, pantalla.y)
		var alt_vp := float(alt_teclado) / maxf(0.1, escala_vp)
		var y_obj := maxf(MARGEN_PANTALLA, pantalla.y - alt_vp - panel_codigo.size.y - MARGEN_PANTALLA)
		_mover_panel_codigo(Vector2(panel_codigo.position.x, y_obj))
	else:
		_mantener_panel_en_pantalla()


func _mantener_panel_en_pantalla() -> void:
	if panel_codigo == null or get_viewport() == null:
		return
	var pantalla: Vector2 = get_viewport().get_visible_rect().size
	if pantalla.x <= 0.0 or pantalla.y <= 0.0:
		return
	panel_codigo.size = Vector2(
		minf(panel_codigo.size.x, maxf(TAMANO_MINIMO_PANEL.x, pantalla.x - MARGEN_PANTALLA * 2.0)),
		minf(panel_codigo.size.y, maxf(ALTO_PANEL_MINIMIZADO, pantalla.y - MARGEN_PANTALLA * 2.0))
	)
	_mover_panel_codigo(panel_codigo.position)


func _on_boton_minimizar_pressed() -> void:
	if contenido_codigo.visible:
		alto_panel_expandido = panel_codigo.size.y
	contenido_codigo.visible = not contenido_codigo.visible
	panel_codigo.size.y = alto_panel_expandido if contenido_codigo.visible else ALTO_PANEL_MINIMIZADO
	for esquina in [
		$PanelCodigo/EsquinaSuperiorIzquierda,
		$PanelCodigo/EsquinaSuperiorDerecha,
		$PanelCodigo/EsquinaInferiorIzquierda,
		$PanelCodigo/EsquinaInferiorDerecha
	]:
		esquina.visible = contenido_codigo.visible
	boton_minimizar.text = "_" if contenido_codigo.visible else "+"
	boton_minimizar.tooltip_text = "Minimizar la consola" if contenido_codigo.visible else "Abrir la consola"
	_mantener_panel_en_pantalla()



func _on_button_pressed() -> void:
	if CodeExecutor.ejecutando:
		if CodeExecutor.modo_paso_a_paso:
			CodeExecutor.continuar_todo()
			boton_ejecutar.text = "Detener"
			if boton_paso != null:
				boton_paso.disabled = true
			return
		CodeExecutor.detener_ejecucion()
		boton_ejecutar.text = "Deteniendo..."
		return

	_limpiar_resaltado_lineas()
	_solicitar_guardado_codigo()
	_actualizar_estado_botones_ejecucion(true)
	if AudioManager != null:
		AudioManager.reproducir_codigo_ejecutar()

	var resultado: Dictionary = await CodeExecutor.ejecutar_codigo(
		caja_codigo.text,
		ejecutar_movimiento_spid,
		evaluar_condicion_spid,
		false
	)

	_actualizar_estado_botones_ejecucion(false)

	if resultado.get("success", false):
		print("Programa completado correctamente.")
	else:
		print("Error A.D.A: ", resultado.get("error_message", ""))


func _on_boton_paso_pressed() -> void:
	if not CodeExecutor.ejecutando:
		_limpiar_resaltado_lineas()
		_solicitar_guardado_codigo()
		if AudioManager != null:
			AudioManager.reproducir_codigo_ejecutar()
		if boton_ejecutar != null:
			boton_ejecutar.text = "CONTINUAR"
		if boton_paso != null:
			boton_paso.text = "SIGUIENTE"
		if boton_reset_base != null:
			boton_reset_base.disabled = true

		var resultado: Dictionary = await CodeExecutor.ejecutar_codigo(
			caja_codigo.text,
			ejecutar_movimiento_spid,
			evaluar_condicion_spid,
			true
		)

		_actualizar_estado_botones_ejecucion(false)
		if resultado.get("success", false):
			print("Programa completado correctamente paso a paso.")
		else:
			print("Error A.D.A: ", resultado.get("error_message", ""))
	elif CodeExecutor.modo_paso_a_paso:
		CodeExecutor.avanzar_un_paso()


func _on_boton_reset_base_pressed() -> void:
	if CodeExecutor.ejecutando:
		return
	var mundo := get_parent()
	if mundo != null and mundo.has_method("resetear_posicion_spid"):
		mundo.resetear_posicion_spid()
		_limpiar_resaltado_lineas()
		if transmision_ada != null:
			transmision_ada.mostrar_mensaje(
				"Spid reposicionado en la base central (0, 0).",
				"progreso",
				3.5
			)



func _actualizar_estado_botones_ejecucion(ejecutando_ahora: bool) -> void:
	if boton_ejecutar != null:
		boton_ejecutar.text = "Detener" if ejecutando_ahora else "EJECUTAR"
	if boton_paso != null:
		boton_paso.disabled = false
		boton_paso.text = "PASO A PASO"
	if boton_reset_base != null:
		boton_reset_base.disabled = ejecutando_ahora


func ejecutar_movimiento_spid(
	comando: String,
	pasos: int
) -> Dictionary:
	if mi_spid == null:
		return _crear_error_comando(
			"ejecucion",
			"Spid no está asignado en el Inspector."
		)

	print(
		"Ejecutando: ",
		comando,
		" (",
		pasos,
		" pasos)"
	)

	if comando == "norte":
		return await mi_spid.norte(pasos)

	if comando == "sur":
		return await mi_spid.sur(pasos)

	if comando == "este":
		return await mi_spid.este(pasos)

	if comando == "oeste":
		return await mi_spid.oeste(pasos)

	if comando == "mover":
		return await mi_spid.mover("norte", pasos)

	if comando == "minar":
		if minerales_spid >= CAPACIDAD_SPID:
			return _crear_error_comando(
				"ejecucion",
				"El inventario dspid está lleno."
			)

		return await mi_spid.minar()

	if comando == "transferir":
		return await procesar_transferencia()

	return _crear_error_comando(
		"ejecucion",
		"Spid no conoce el comando '" + comando + "'."
	)

func evaluar_condicion_spid(condicion: String) -> bool:
	if mi_spid == null:
		return false
	if condicion in ["True", "true"]:
		return true
	if condicion in ["False", "false"]:
		return false
	if condicion in ["spid.hay_mineral()", "hay_mineral()"]:
		return mi_spid.hay_mineral()
	if condicion in ["spid.tiene_espacio()", "tiene_espacio()"]:
		return minerales_spid < CAPACIDAD_SPID
	if condicion in ["spid.en_base()", "en_base()"]:
		var mundo = get_parent()
		if mundo != null and mundo.has_method("spid_esta_en_casilla_transferencia"):
			return mundo.spid_esta_en_casilla_transferencia(mi_spid)
		return false

	var regex_comp := RegEx.new()
	if regex_comp.compile("^(?i)(spid\\.)?(minerales_en_nave|minerales_en_spid|minerales_en_rover|minerales)\\(\\)\\s*(<|<=|>|>=|==|!=)\\s*(\\d+)$") == OK:
		var match := regex_comp.search(condicion)
		if match != null:
			var target_var := match.get_string(2).to_lower()
			var operador := match.get_string(3)
			var valor_meta := int(match.get_string(4))
			var valor_actual: int = minerales_nave
			if target_var in ["minerales_en_spid", "minerales_en_rover"]:
				valor_actual = minerales_spid

			match operador:
				"<":
					return valor_actual < valor_meta
				"<=":
					return valor_actual <= valor_meta
				">":
					return valor_actual > valor_meta
				">=":
					return valor_actual >= valor_meta
				"==":
					return valor_actual == valor_meta
				"!=":
					return valor_actual != valor_meta

	return false

func _on_boton_cerrar_pressed() -> void:
	# Ocultamos el panel directamente
	panel_tienda.hide()
	boton_sistema_ada.show()
	if transmision_ada != null and ada_visible_antes_tienda:
		transmision_ada.establecer_panel_abierto(true)
	ada_visible_antes_tienda = false
	
	# Restauramos el botón principal para poder volver a abrir la tienda.
	boton_tienda.text = "MEJORAS"
	boton_tienda.show()
	if boton_archivo != null:
		boton_archivo.show()
	if boton_tutorial != null:
		boton_tutorial.show()
	if boton_fases != null:
		boton_fases.show()
	if boton_pausa != null:
		boton_pausa.show()
	if panel_codigo != null:
		panel_codigo.show()
	if brujula != null:
		brujula.show()
	if fase_tutorial_pendiente != -1:
		var f := fase_tutorial_pendiente
		fase_tutorial_pendiente = -1
		_verificar_y_mostrar_tutorial_fase(f)

	
func actualizar_contadores() -> void:
	if label_nave != null:
		var v := int(nave_colores.get("verde", 0))
		var m := int(nave_colores.get("morado", 0))
		var a := int(nave_colores.get("azul", 0))
		if m > 0 or a > 0:
			label_nave.text = ": %dV %dM %dA (Máx %d)" % [v, m, a, CAPACIDAD_NAVE]
		else:
			label_nave.text = ": %d/%d" % [v, CAPACIDAD_NAVE]
	if label_spid != null:
		#Spid
		label_spid.text = ": " + str(minerales_spid) + "/" + str(CAPACIDAD_SPID)


# Aplica solamente el estado persistente que corresponde a la interfaz.
func aplicar_progreso(progress: Dictionary) -> void:
	if progress.is_empty():
		print("PanelMision antes: progress_empty=true objective_id=", MissionService.objective_id)
	MissionService.aplicar_progreso(progress)
	if progress.is_empty():
		print("PanelMision después: objective_id=", MissionService.objective_id,
			" estado_actual=", MissionService.estado_actual,
			" completed_missions_count=", MissionService.completed_missions.size())
		print("PanelMision antes de actualizar: objective_id=", MissionService.objective_id)
	actualizar_panel_mision()
	var misiones_completas: Array = MissionService.get_completed_missions()
	var mundo_node := get_parent()
	if mundo_node != null and mundo_node.has_method("get_map_tier"):
		if ("comprar_sector_4x3" in misiones_completas or "patrulla_lista" in misiones_completas or "barrido_listas_autonomo" in misiones_completas or GestorSintaxis.esta_desbloqueada("listas")):
			if mundo_node.get_map_tier() < 4:
				mundo_node.aplicar_progreso_mapa(4)
		elif ("comprar_mapa_3x3" in misiones_completas or "comprar_sector_3x3" in misiones_completas or "comprar_telemetria" in misiones_completas or "telemetria_dinamica" in misiones_completas):
			if mundo_node.get_map_tier() < 3:
				mundo_node.aplicar_progreso_mapa(3)
	if "recolectar_primer_mineral" in misiones_completas and 0 not in fases_tutorial_mostradas:
		fases_tutorial_mostradas.append(0)
	if "ruta_calibracion" in misiones_completas and 1 not in fases_tutorial_mostradas:
		fases_tutorial_mostradas.append(1)
	ultima_fase_registrada = _obtener_fase_actual()

	minerales_nave = maxi(
		0,
		int(progress.get("minerals_ship", 0))
	)
	var by_color = progress.get("minerals_by_color", {})
	if typeof(by_color) == TYPE_DICTIONARY and not by_color.is_empty():
		nave_colores["verde"] = maxi(0, int(by_color.get("verde", 0)))
		nave_colores["morado"] = maxi(0, int(by_color.get("morado", 0)))
		nave_colores["azul"] = maxi(0, int(by_color.get("azul", 0)))
		var suma_c := int(nave_colores["verde"]) + int(nave_colores["morado"]) + int(nave_colores["azul"])
		if suma_c > 0:
			minerales_nave = suma_c
	else:
		nave_colores = {"verde": minerales_nave, "morado": 0, "azul": 0}

	minerales_spid = maxi(
		0,
		int(progress.get("minerals_spid", 0))
	)
	tolva_colores = {"verde": minerales_spid, "morado": 0, "azul": 0}

	var hardware = progress.get("hardware_upgrades", {})
	if typeof(hardware) == TYPE_DICTIONARY:
		for clave in hardware_niveles.keys():
			hardware_niveles[clave] = maxi(0, int(hardware.get(clave, 0)))
	else:
		for clave in hardware_niveles.keys():
			hardware_niveles[clave] = 0
	mineria_rapida_desbloqueada = int(hardware_niveles.get("drill_speed", 0)) > 0
	_aplicar_efectos_hardware()

	actualizar_contadores()
	actualizar_mejoras_visual()
	_mostrar_mensaje_inicial_ada()


func _aplicar_efectos_hardware() -> void:
	var n_drill_tier: int = clampi(int(hardware_niveles.get("drill_tier", 0)), 0, HARDWARE_CONFIG["drill_tier"]["valores"].size() - 1)
	var n_drill: int = clampi(int(hardware_niveles.get("drill_speed", 0)), 0, HARDWARE_CONFIG["drill_speed"]["valores"].size() - 1)
	var n_move: int = clampi(int(hardware_niveles.get("move_speed", 0)), 0, HARDWARE_CONFIG["move_speed"]["valores"].size() - 1)
	var n_spid: int = clampi(int(hardware_niveles.get("spid_capacity", 0)), 0, HARDWARE_CONFIG["spid_capacity"]["valores"].size() - 1)
	var n_ship: int = clampi(int(hardware_niveles.get("ship_capacity", 0)), 0, HARDWARE_CONFIG["ship_capacity"]["valores"].size() - 1)
	var n_ref: int = clampi(int(hardware_niveles.get("refinery_mult", 0)), 0, HARDWARE_CONFIG["refinery_mult"]["valores"].size() - 1)

	CAPACIDAD_SPID = int(HARDWARE_CONFIG["spid_capacity"]["valores"][n_spid])
	CAPACIDAD_NAVE = int(HARDWARE_CONFIG["ship_capacity"]["valores"][n_ship])
	multiplicador_refinado = float(HARDWARE_CONFIG["refinery_mult"]["valores"][n_ref])
	mineria_rapida_desbloqueada = n_drill > 0

	if mi_spid != null:
		mi_spid.tiempo_minado = float(HARDWARE_CONFIG["drill_speed"]["valores"][n_drill])
		if "nivel_taladro" in mi_spid:
			mi_spid.nivel_taladro = n_drill_tier
		if "tiempo_paso" in mi_spid:
			mi_spid.tiempo_paso = float(HARDWARE_CONFIG["move_speed"]["valores"][n_move])


var _ultimo_aviso_taladro_msec: int = 0


func _on_minado_bloqueado_taladro(tipo_m: String, nivel_req: int, _nivel_actual: int) -> void:
	var mundo_node := get_parent()
	if mundo_node != null and mundo_node.has_method("garantizar_vetas_minables"):
		mundo_node.garantizar_vetas_minables()
	var ahora := Time.get_ticks_msec()
	if _ultimo_aviso_taladro_msec > 0 and (ahora - _ultimo_aviso_taladro_msec) < 5000:
		return
	_ultimo_aviso_taladro_msec = ahora
	if transmision_ada != null:
		transmision_ada.mostrar_mensaje(
			"Potencia de Taladro insuficiente para mineral %s. Mejora Potencia de Taladro a Nv. %d en Hardware, o filtra con spid.tipo_mineral()." % [tipo_m, nivel_req],
			"error",
			5.5,
			true
		)


func get_progress_state() -> Dictionary:
	var mundo := get_parent()

	return {
		"minerals_ship": minerales_nave,
		"minerals_spid": minerales_spid,
		"minerals_by_color": nave_colores.duplicate(true),
		"map_tier": mundo.get_map_tier() if mundo != null else 0,
		"unlocked_syntax": GestorSintaxis.get_sintaxis_desbloqueada(),
		"current_mission_id": MissionService.objective_id,
		"completed_missions": MissionService.get_completed_missions(),
		"unlocked_knowledge": MissionService.get_unlocked_knowledge(),
		"hardware_upgrades": hardware_niveles.duplicate(true)
	}


func _solicitar_guardado_progreso() -> void:
	ProgressService.save_progress(get_progress_state())
	_solicitar_guardado_codigo()


func _solicitar_guardado_codigo() -> void:
	if caja_codigo == null:
		return
	if Supabase.is_authenticated() or ProgressService.has_local_session():
		ProgressService.save_local_code(caja_codigo.text)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		_solicitar_guardado_codigo()


func actualizar_mejoras_visual() -> void:
	var mundo := get_parent()
	var while_on := GestorSintaxis.esta_desbloqueada("while")
	var for_on := GestorSintaxis.esta_desbloqueada("for")
	var if_on := GestorSintaxis.esta_desbloqueada("if")

	var exp1_on: bool = mundo != null and bool(mundo.corredor_1x3_desbloqueado)
	var exp2_on: bool = mundo != null and bool(mundo.casillas_extra_desbloqueadas)
	var _exp3_on: bool = mundo != null and bool(mundo.mapa_3x3_desbloqueado)
	var fase3_completada: bool = "senales_inciertas" in MissionService.get_completed_missions()
	var calibracion_completada: bool = "ruta_calibracion" in MissionService.get_completed_missions()
	var trabajo_continuo_completado: bool = "trabajo_continuo" in MissionService.get_completed_missions()
	var cuota_completada: bool = "cuota_suministro" in MissionService.get_completed_missions()

	if boton_while != null:
		boton_while.disabled = while_on
		boton_while.text = "BUCLE WHILE\nDESBLOQUEADO" if while_on else "BUCLE WHILE\nPOR MISIÓN"
	if boton_if != null:
		boton_if.disabled = true
		boton_if.text = "IF / ELSE\nINSTALADO" if if_on else "IF / ELSE\nEN SECTOR 2X3"
	if boton_for != null:
		boton_for.disabled = true
		boton_for.text = "BUCLE FOR\nINSTALADO" if for_on else "BUCLE FOR\nEN CICLO FOR"

	var sector_3x3_on: bool = (
		(mundo != null and mundo.mapa_3x3_desbloqueado)
		or "comprar_sector_3x3" in MissionService.get_completed_missions()
		or "calibracion_variables" in MissionService.get_completed_missions()
		or MissionService.objective_id == "calibracion_variables"
	)
	var patrulla_on: bool = (
		"patrulla_autonoma" in MissionService.get_completed_missions()
		or (MissionService.objective_id == "patrulla_autonoma" and MissionService.objective_completed)
		or MissionService.objective_id == "comprar_sector_3x3"
		or sector_3x3_on
	)
	if boton_variables != null:
		boton_variables.disabled = not (patrulla_on and not sector_3x3_on)
		if sector_3x3_on:
			boton_variables.text = "SECTOR 3X3\nDESBLOQUEADO"
		elif not patrulla_on:
			boton_variables.text = "SECTOR 3X3\nTRAS ROVER AUTÓNOMO"
		else:
			boton_variables.text = "SECTOR 3X3\n10 MINERALES"

	var telemetria_on: bool = (
		GestorSintaxis.esta_desbloqueada("tamano_mundo")
		or "comprar_telemetria" in MissionService.get_completed_missions()
		or "telemetria_dinamica" in MissionService.get_completed_missions()
		or MissionService.objective_id == "telemetria_dinamica"
	)
	var variables_completada: bool = (
		"calibracion_variables" in MissionService.get_completed_missions()
		or (MissionService.objective_id == "calibracion_variables" and MissionService.objective_completed)
		or MissionService.objective_id == "comprar_telemetria"
		or telemetria_on
	)
	if boton_telemetria != null:
		boton_telemetria.disabled = not (variables_completada and not telemetria_on)
		if telemetria_on:
			boton_telemetria.text = "TELEMETRÍA\nDESBLOQUEADO"
		elif not variables_completada:
			boton_telemetria.text = "TELEMETRÍA\nTRAS VARIABLES"
		else:
			boton_telemetria.text = "TELEMETRÍA\n10 MINERALES"

	var sector_4x3_on: bool = (
		GestorSintaxis.esta_desbloqueada("listas")
		or "comprar_sector_4x3" in MissionService.get_completed_missions()
		or "patrulla_lista" in MissionService.get_completed_missions()
		or MissionService.objective_id == "patrulla_lista"
	)
	var telemetria_completada: bool = (
		"telemetria_dinamica" in MissionService.get_completed_missions()
		or (MissionService.objective_id == "telemetria_dinamica" and MissionService.objective_completed)
		or MissionService.objective_id == "comprar_sector_4x3"
		or sector_4x3_on
	)
	if boton_sector_4x3 != null:
		boton_sector_4x3.disabled = not (telemetria_completada and not sector_4x3_on)
		if sector_4x3_on:
			boton_sector_4x3.text = "SECTOR 4X3\nDESBLOQUEADO"
		elif not telemetria_completada:
			boton_sector_4x3.text = "SECTOR 4X3\nTRAS TELEMETRÍA"
		else:
			boton_sector_4x3.text = "SECTOR 4X3\n15 MINERALES"

	var sector_4x4_on: bool = (
		GestorSintaxis.esta_desbloqueada("def")
		or "comprar_sector_4x4" in MissionService.get_completed_missions()
		or "rutina_funciones" in MissionService.get_completed_missions()
		or MissionService.objective_id == "rutina_funciones"
	)
	var listas_completadas: bool = (
		"barrido_listas_autonomo" in MissionService.get_completed_missions()
		or (MissionService.objective_id == "barrido_listas_autonomo" and MissionService.objective_completed)
		or MissionService.objective_id == "comprar_sector_4x4"
		or sector_4x4_on
	)
	if boton_sector_4x4 != null:
		boton_sector_4x4.disabled = not (listas_completadas and not sector_4x4_on)
		if sector_4x4_on:
			boton_sector_4x4.text = "SECTOR 4X4\nDESBLOQUEADO"
		elif not listas_completadas:
			boton_sector_4x4.text = "SECTOR 4X4\nTRAS LISTAS"
		else:
			boton_sector_4x4.text = "SECTOR 4X4\n20 MINERALES"

	var sector_5x4_on: bool = (
		GestorSintaxis.esta_desbloqueada("parametros_def")
		or "comprar_sector_5x4" in MissionService.get_completed_missions()
		or "funciones_parametrizadas" in MissionService.get_completed_missions()
		or MissionService.objective_id == "funciones_parametrizadas"
	)
	var funciones_completadas: bool = (
		"rutina_funciones" in MissionService.get_completed_missions()
		or (MissionService.objective_id == "rutina_funciones" and MissionService.objective_completed)
		or MissionService.objective_id == "comprar_sector_5x4"
		or sector_5x4_on
	)
	if boton_sector_5x4 != null:
		boton_sector_5x4.disabled = not (funciones_completadas and not sector_5x4_on)
		if sector_5x4_on:
			boton_sector_5x4.text = "SECTOR 5X4\nDESBLOQUEADO"
		elif not funciones_completadas:
			boton_sector_5x4.text = "SECTOR 5X4\nTRAS RUTINAS"
		else:
			boton_sector_5x4.text = "SECTOR 5X4\n25 MINERALES"

	var sector_5x5_on: bool = (
		"comprar_sector_5x5" in MissionService.get_completed_missions()
		or "barrido_columnas" in MissionService.get_completed_missions()
		or MissionService.objective_id == "barrido_columnas"
	)
	var parametros_completados: bool = (
		"funciones_parametrizadas" in MissionService.get_completed_missions()
		or (MissionService.objective_id == "funciones_parametrizadas" and MissionService.objective_completed)
		or MissionService.objective_id == "comprar_sector_5x5"
		or sector_5x5_on
	)
	if boton_sector_5x5 != null:
		boton_sector_5x5.disabled = not (parametros_completados and not sector_5x5_on)
		if sector_5x5_on:
			boton_sector_5x5.text = "SECTOR 5X5\nDESBLOQUEADO"
		elif not parametros_completados:
			boton_sector_5x5.text = "SECTOR 5X5\nTRAS PARÁMETROS"
		else:
			boton_sector_5x5.text = "SECTOR 5X5\n30 MINERALES"

	var protocolo_on: bool = (
		GestorSintaxis.esta_desbloqueada("tiene_espacio")
		or "comprar_protocolo_maestro" in MissionService.get_completed_missions()
		or "protocolo_maestro" in MissionService.get_completed_missions()
		or MissionService.objective_id == "protocolo_maestro"
	)
	var barrido_completado: bool = (
		"barrido_columnas" in MissionService.get_completed_missions()
		or (MissionService.objective_id == "barrido_columnas" and MissionService.objective_completed)
		or MissionService.objective_id == "comprar_protocolo_maestro"
		or protocolo_on
	)
	if boton_protocolo_maestro != null:
		boton_protocolo_maestro.disabled = not (barrido_completado and not protocolo_on)
		if protocolo_on:
			boton_protocolo_maestro.text = "PROTOCOLO MAESTRO\nDESBLOQUEADO"
		elif not barrido_completado:
			boton_protocolo_maestro.text = "PROTOCOLO MAESTRO\nTRAS BARRIDO"
		else:
			boton_protocolo_maestro.text = "PROTOCOLO MAESTRO\n35 MINERALES"

	if boton_expansion != null:
		boton_expansion.disabled = exp1_on
		boton_expansion.text = "CORREDOR 1X3\nDESBLOQUEADO" if exp1_on else "CORREDOR 1X3\n1 MINERAL"
	if boton_expansion_2 != null:
		boton_expansion_2.disabled = not (exp1_on and calibracion_completada and trabajo_continuo_completado and cuota_completada and not exp2_on)
		if exp2_on:
			boton_expansion_2.text = "+3 CASILLAS\nDESBLOQUEADO"
		elif not calibracion_completada:
			boton_expansion_2.text = "+3 CASILLAS\nCOMPLETA CALIBRACIÓN"
		elif not trabajo_continuo_completado:
			boton_expansion_2.text = "+3 CASILLAS\nCOMPLETA\nTRABAJO CONTINUO"
		elif not cuota_completada:
			boton_expansion_2.text = "+3 CASILLAS\nCOMPLETA\nCUOTA DE SUMINISTRO"
		else:
			boton_expansion_2.text = "+3 CASILLAS\n10 MINERALES" if exp1_on else "+3 CASILLAS\nBLOQUEADO"
	var ciclo_for_comprado: bool = for_on or ("comprar_mapa_3x3" in MissionService.get_completed_missions())
	if boton_expansion_3 != null:
		boton_expansion_3.disabled = not (exp2_on and fase3_completada and not ciclo_for_comprado)
		if ciclo_for_comprado:
			boton_expansion_3.text = "CICLO FOR\nDESBLOQUEADO"
		elif not exp2_on:
			boton_expansion_3.text = "CICLO FOR\nREQUIERE SECTOR 2X3"
		elif not fase3_completada:
			boton_expansion_3.text = "CICLO FOR\nTRAS MISIÓN IF / ELSE"
		else:
			boton_expansion_3.text = "CICLO FOR\n20 MINERALES"

	if boton_mineria != null:
		boton_mineria.disabled = mineria_rapida_desbloqueada
		boton_mineria.text = "MINERÍA RÁPIDA\nINSTALADO" if mineria_rapida_desbloqueada else "MINERÍA RÁPIDA\n15 MINERALES"

	if linea_prog_1 != null:
		linea_prog_1.default_color = Color(0.2, 0.8, 1.0) if while_on else Color(0.3, 0.33, 0.38)
	if linea_prog_2 != null:
		linea_prog_2.default_color = Color(0.2, 0.8, 1.0) if if_on else Color(0.3, 0.33, 0.38)
	if linea_prog_3 != null:
		linea_prog_3.default_color = Color(0.2, 0.8, 1.0) if for_on else Color(0.3, 0.33, 0.38)
	if linea_prog_4 != null:
		linea_prog_4.default_color = Color(0.2, 0.8, 1.0) if sector_3x3_on else Color(0.3, 0.33, 0.38)

	if linea_terr_1 != null:
		linea_terr_1.default_color = Color(0.3, 0.9, 0.5) if exp1_on else Color(0.3, 0.33, 0.38)
	if linea_terr_2 != null:
		linea_terr_2.default_color = Color(0.3, 0.9, 0.5) if exp2_on else Color(0.3, 0.33, 0.38)
	if linea_terr_3 != null:
		linea_terr_3.default_color = Color(0.3, 0.9, 0.5) if ciclo_for_comprado else Color(0.3, 0.33, 0.38)

	if linea_hard_1 != null:
		linea_hard_1.default_color = Color(1.0, 0.84, 0.0) if mineria_rapida_desbloqueada else Color(0.3, 0.33, 0.38)

	_renderizar_centro_mejoras()


const ARBOL_MEJORAS: Array[Dictionary] = [
	# 1. TERRENO MODULAR
	{
		"id": "EXPANSION_1",
		"fase": "CORREDOR 1X3",
		"desc": "Desbloquea un corredor lineal de tres casillas para calibrar el Spid y aprender secuencias.",
		"costo": 1,
		"cat": "espacio"
	},
	{
		"id": "EXPANSION_2",
		"fase": "SECTOR 2X3 (+3 CASILLAS)",
		"desc": "Agrega tres casillas y depósitos aleatorios. Instala los condicionales IF / ELIF / ELSE y operadores lógicos (and / or).",
		"costo": 10,
		"cat": "espacio"
	},
	{
		"id": "EXPANSION_3",
		"fase": "SECTOR 3X3",
		"desc": "Expande el terreno a un cuadrante de 3x3 casillas. Instala automáticamente el bucle FOR y range().",
		"costo": 20,
		"cat": "espacio"
	},
	{
		"id": "SECTOR_4X3",
		"fase": "SECTOR 4X3 Y LISTAS",
		"desc": "Expande a 4x3 casillas y desbloquea listas [...], len(), append(), pop(), índices y spid.mover().",
		"costo": 15,
		"cat": "espacio"
	},
	{
		"id": "SECTOR_4X4",
		"fase": "SECTOR 4X4 Y FUNCIONES",
		"desc": "Expande el terreno a 4x4 casillas y desbloquea funciones propias con 'def mi_rutina():' y 'return'.",
		"costo": 20,
		"cat": "espacio"
	},
	{
		"id": "SECTOR_5X4",
		"fase": "SECTOR 5X4 Y PARÁMETROS",
		"desc": "Expande el terreno a 5x4 casillas y desbloquea argumentos en funciones 'def rutina(pasos):'.",
		"costo": 25,
		"cat": "espacio"
	},
	{
		"id": "SECTOR_5X5",
		"fase": "SECTOR 5X5 CUADRANTE",
		"desc": "Expande el asteroide a un cuadrante completo de 5x5 casillas para el barrido sistemático bidimensional.",
		"costo": 30,
		"cat": "espacio"
	},
	{
		"id": "SECTOR_6X5",
		"fase": "SECTOR 6X5",
		"desc": "Expande el asteroide a 6 de ancho × 5 de largo (30 casillas) con hasta 7 vetas simultáneas.",
		"costo": 230,
		"cat": "espacio"
	},
	{
		"id": "SECTOR_6X6",
		"fase": "SECTOR 6X6 EXPANDIDO",
		"desc": "Expande el asteroide a 6x6 casillas (36 casillas) con hasta 8 vetas simultáneas y 30% de azules.",
		"costo": 320,
		"cat": "espacio"
	},
	{
		"id": "SECTOR_6X7",
		"fase": "SECTOR 6X7",
		"desc": "Expande el asteroide a 6x7 casillas (42 casillas) con hasta 9 vetas activas.",
		"costo": 430,
		"cat": "espacio"
	},
	{
		"id": "SECTOR_7X7",
		"fase": "SECTOR 7X7",
		"desc": "Expande el asteroide a 7x7 casillas (49 casillas) con hasta 10 vetas activas.",
		"costo": 560,
		"cat": "espacio"
	},
	{
		"id": "SECTOR_8X7",
		"fase": "SECTOR 8X7",
		"desc": "Expande el asteroide a 8x7 casillas (56 casillas) con hasta 11 vetas activas.",
		"costo": 700,
		"cat": "espacio"
	},
	{
		"id": "SECTOR_8X8",
		"fase": "SECTOR 8X8 MEGACUADRANTE",
		"desc": "Expande el asteroide a 8x8 casillas (64 casillas) con hasta 12 vetas simultáneas. Ideal para algoritmos por coordenadas.",
		"costo": 850,
		"cat": "espacio"
	},

	# 2. SINTAXIS PYTHON
	{
		"id": "BUCLE_WHILE",
		"fase": "BUCLE WHILE",
		"desc": "Estructura de repetición continua mientras una condición sea verdadera. Desbloqueo por misión de calibración.",
		"costo": 0,
		"cat": "bloque"
	},
	{
		"id": "CONDICIONAL_IF",
		"fase": "CONDICIONAL IF / ELSE",
		"desc": "Toma de decisiones lógicas en base al estado de los sensores. Se instala automáticamente con el Sector 2x3.",
		"costo": 0,
		"cat": "bloque"
	},
	{
		"id": "BUCLE_FOR",
		"fase": "BUCLE FOR",
		"desc": "Repetición exacta de instrucciones mediante range(N). Se instala automáticamente con el Sector 3x3.",
		"costo": 0,
		"cat": "bloque"
	},
	{
		"id": "VARIABLES",
		"fase": "VARIABLES DINÁMICAS",
		"desc": "Almacena datos en memoria para reutilizarlos en métodos y bucles del Spid. Disponible tras patrulla.",
		"costo": 10,
		"cat": "bloque"
	},

	# 3. SISTEMAS DEL SPID
	{
		"id": "TELEMETRIA",
		"fase": "TELEMETRÍA DINÁMICA",
		"desc": "Permite consultar dimensiones con spid.tamano_mundo() y controlar bucles con 'break' y 'continue'.",
		"costo": 10,
		"cat": "sistema"
	},
	{
		"id": "MINERIA_RAPIDA",
		"fase": "MINERÍA RÁPIDA",
		"desc": "Optimiza el taladro del Spid reduciendo el tiempo de extracción de mineral de 3 a 1 segundo.",
		"costo": 15,
		"cat": "sistema"
	},
	{
		"id": "PROTOCOLO_MAESTRO",
		"fase": "PROTOCOLO MAESTRO",
		"desc": "Sensor de tolva 'spid.tiene_espacio()' y autonomía total para barrido y extracción masiva de cuadrante 5x5.",
		"costo": 35,
		"cat": "sistema"
	},
	{
		"id": "SENSORES_COLOR",
		"fase": "SENSORES DE COLOR Y BODEGA",
		"desc": "Habilita lógica de prioridad con spid.tipo_mineral(), spid.puede_minar() y saldos por color en nave (verdes/morados/azules_en_nave()). Se activa al desbloquear el Sector 6×6.",
		"costo": 0,
		"cat": "bloque"
	},
	{
		"id": "NAVEGACION_GPS",
		"fase": "NAVEGACIÓN POR COORDENADAS GPS",
		"desc": "Domina spid.pos_x(), spid.pos_y() y spid.en_base() para algoritmos de retorno automático en el Megacuadrante 8×8.",
		"costo": 0,
		"cat": "bloque"
	},
	{
		"id": "REACTOR_SALTO",
		"fase": "REACTOR DE SALTO",
		"desc": "Núcleo final de propulsión para la Nave Nodriza. Requiere Sector 8×8 y Protocolo Maestro. Tras instalarlo, completa la prueba autónoma en 8×8 para despegar.",
		"costo": 900,
		"cat": "sistema"
	}
]


func _renderizar_centro_mejoras() -> void:
	if not is_instance_valid(grid_mejoras):
		return

	if is_instance_valid(label_saldo_tienda):
		label_saldo_tienda.text = "Nave: %d Verdes · %d Morados · %d Azules (Máx: %d c/u)" % [
			int(nave_colores.get("verde", 0)),
			int(nave_colores.get("morado", 0)),
			int(nave_colores.get("azul", 0)),
			CAPACIDAD_NAVE
		]

	for child in grid_mejoras.get_children():
		child.queue_free()

	var mundo := get_parent()
	var while_on := GestorSintaxis.esta_desbloqueada("while")
	var for_on := GestorSintaxis.esta_desbloqueada("for")
	var if_on := GestorSintaxis.esta_desbloqueada("if")

	var exp1_on: bool = mundo != null and bool(mundo.corredor_1x3_desbloqueado)
	var exp2_on: bool = mundo != null and bool(mundo.casillas_extra_desbloqueadas)
	var completed := MissionService.get_completed_missions()
	var calibracion_completada: bool = "ruta_calibracion" in completed
	var trabajo_continuo_completado: bool = "trabajo_continuo" in completed
	var cuota_completada: bool = "cuota_suministro" in completed
	var fase3_completada: bool = "senales_inciertas" in completed
	var ciclo_for_comprado: bool = for_on or ("comprar_mapa_3x3" in completed)

	var sector_3x3_on: bool = (
		(mundo != null and mundo.mapa_3x3_desbloqueado)
		or "comprar_sector_3x3" in completed
		or "calibracion_variables" in completed
		or MissionService.objective_id == "calibracion_variables"
	)
	var patrulla_on: bool = (
		"patrulla_autonoma" in completed
		or (MissionService.objective_id == "patrulla_autonoma" and MissionService.objective_completed)
		or MissionService.objective_id == "comprar_sector_3x3"
		or sector_3x3_on
	)
	var telemetria_on: bool = (
		GestorSintaxis.esta_desbloqueada("tamano_mundo")
		or "comprar_telemetria" in completed
		or "telemetria_dinamica" in completed
		or MissionService.objective_id == "telemetria_dinamica"
	)
	var variables_completada: bool = (
		"calibracion_variables" in completed
		or (MissionService.objective_id == "calibracion_variables" and MissionService.objective_completed)
		or MissionService.objective_id == "comprar_telemetria"
		or telemetria_on
	)
	var sector_4x3_on: bool = (
		GestorSintaxis.esta_desbloqueada("listas")
		or "comprar_sector_4x3" in completed
		or "patrulla_lista" in completed
		or MissionService.objective_id == "patrulla_lista"
	)
	var telemetria_completada: bool = (
		"telemetria_dinamica" in completed
		or (MissionService.objective_id == "telemetria_dinamica" and MissionService.objective_completed)
		or MissionService.objective_id == "comprar_sector_4x3"
		or sector_4x3_on
	)
	var sector_4x4_on: bool = (
		GestorSintaxis.esta_desbloqueada("def")
		or "comprar_sector_4x4" in completed
		or "rutina_funciones" in completed
		or MissionService.objective_id == "rutina_funciones"
	)
	var listas_completadas: bool = (
		"barrido_listas_autonomo" in completed
		or (MissionService.objective_id == "barrido_listas_autonomo" and MissionService.objective_completed)
		or MissionService.objective_id == "comprar_sector_4x4"
		or sector_4x4_on
	)
	var sector_5x4_on: bool = (
		GestorSintaxis.esta_desbloqueada("parametros_def")
		or "comprar_sector_5x4" in completed
		or "funciones_parametrizadas" in completed
		or MissionService.objective_id == "funciones_parametrizadas"
	)
	var funciones_completadas: bool = (
		"rutina_funciones" in completed
		or (MissionService.objective_id == "rutina_funciones" and MissionService.objective_completed)
		or MissionService.objective_id == "comprar_sector_5x4"
		or sector_5x4_on
	)
	var sector_5x5_on: bool = (
		"comprar_sector_5x5" in completed
		or "barrido_columnas" in completed
		or MissionService.objective_id == "barrido_columnas"
	)
	var parametros_completados: bool = (
		"funciones_parametrizadas" in completed
		or (MissionService.objective_id == "funciones_parametrizadas" and MissionService.objective_completed)
		or MissionService.objective_id == "comprar_sector_5x5"
		or sector_5x5_on
	)
	var protocolo_on: bool = (
		GestorSintaxis.esta_desbloqueada("tiene_espacio")
		or "comprar_protocolo_maestro" in completed
		or "protocolo_maestro" in completed
		or MissionService.objective_id == "protocolo_maestro"
	)
	var barrido_completado: bool = (
		"barrido_columnas" in completed
		or (MissionService.objective_id == "barrido_columnas" and MissionService.objective_completed)
		or MissionService.objective_id == "comprar_protocolo_maestro"
		or protocolo_on
	)

	var estados_items: Dictionary = {}
	for item in ARBOL_MEJORAS:
		var ya_desbloqueado: bool = false
		var prerrequisito: bool = true
		var motivo_bloqueo: String = "BLOQUEADO"
		var fn_compra: Callable = Callable()

		match item.id:
			"EXPANSION_1":
				ya_desbloqueado = exp1_on
				prerrequisito = true
				fn_compra = Callable(self, "_on_button_expansion_1_pressed")
			"EXPANSION_2":
				ya_desbloqueado = exp2_on
				prerrequisito = exp1_on and calibracion_completada and trabajo_continuo_completado and cuota_completada
				motivo_bloqueo = "Completa Calibración"
				fn_compra = Callable(self, "_on_button_expansion_2_pressed")
			"EXPANSION_3":
				ya_desbloqueado = ciclo_for_comprado
				prerrequisito = exp2_on and fase3_completada
				motivo_bloqueo = "Tras misión IF/ELSE"
				fn_compra = Callable(self, "_on_button_expansion_3_pressed")
			"SECTOR_4X3":
				ya_desbloqueado = sector_4x3_on or (mundo != null and mundo.mapa_4x3_desbloqueado)
				prerrequisito = telemetria_completada or telemetria_on
				motivo_bloqueo = "Tras Telemetría"
				fn_compra = Callable(self, "_on_button_sector_4x3_pressed")
			"SECTOR_4X4":
				ya_desbloqueado = sector_4x4_on
				prerrequisito = listas_completadas
				motivo_bloqueo = "Tras Listas"
				fn_compra = Callable(self, "_on_button_sector_4x4_pressed")
			"SECTOR_5X4":
				ya_desbloqueado = sector_5x4_on
				prerrequisito = funciones_completadas
				motivo_bloqueo = "Tras Funciones"
				fn_compra = Callable(self, "_on_button_sector_5x4_pressed")
			"SECTOR_5X5":
				ya_desbloqueado = sector_5x5_on
				prerrequisito = parametros_completados
				motivo_bloqueo = "Tras Parámetros"
				fn_compra = Callable(self, "_on_button_sector_5x5_pressed")
			"SECTOR_6X5":
				ya_desbloqueado = mundo != null and bool(mundo.get("mapa_6x5_desbloqueado"))
				prerrequisito = sector_5x5_on and (mundo == null or not bool(mundo.get("mapa_6x5_desbloqueado")))
				motivo_bloqueo = "Tras Sector 5×5"
				fn_compra = Callable(self, "_on_button_sector_6x5_pressed")
			"SECTOR_6X6":
				ya_desbloqueado = mundo != null and bool(mundo.get("mapa_6x6_desbloqueado"))
				prerrequisito = (mundo != null and bool(mundo.get("mapa_6x5_desbloqueado"))) and not bool(mundo.get("mapa_6x6_desbloqueado"))
				motivo_bloqueo = "Tras Sector 6×5"
				fn_compra = Callable(self, "_on_button_sector_6x6_pressed")
			"SECTOR_6X7":
				ya_desbloqueado = mundo != null and bool(mundo.get("mapa_6x7_desbloqueado"))
				prerrequisito = (mundo != null and bool(mundo.get("mapa_6x6_desbloqueado"))) and not bool(mundo.get("mapa_6x7_desbloqueado"))
				motivo_bloqueo = "Tras Sector 6×6"
				fn_compra = Callable(self, "_on_button_sector_6x7_pressed")
			"SECTOR_7X7":
				ya_desbloqueado = mundo != null and bool(mundo.get("mapa_7x7_desbloqueado"))
				prerrequisito = (mundo != null and bool(mundo.get("mapa_6x7_desbloqueado"))) and not bool(mundo.get("mapa_7x7_desbloqueado"))
				motivo_bloqueo = "Tras Sector 6×7"
				fn_compra = Callable(self, "_on_button_sector_7x7_pressed")
			"SECTOR_8X7":
				ya_desbloqueado = mundo != null and bool(mundo.get("mapa_8x7_desbloqueado"))
				prerrequisito = (mundo != null and bool(mundo.get("mapa_7x7_desbloqueado"))) and not bool(mundo.get("mapa_8x7_desbloqueado"))
				motivo_bloqueo = "Tras Sector 7×7"
				fn_compra = Callable(self, "_on_button_sector_8x7_pressed")
			"SECTOR_8X8":
				ya_desbloqueado = mundo != null and bool(mundo.get("mapa_8x8_desbloqueado"))
				prerrequisito = (mundo != null and bool(mundo.get("mapa_8x7_desbloqueado"))) and not bool(mundo.get("mapa_8x8_desbloqueado"))
				motivo_bloqueo = "Tras Sector 8×7"
				fn_compra = Callable(self, "_on_button_sector_8x8_pressed")
			"BUCLE_WHILE":
				ya_desbloqueado = while_on
				prerrequisito = false
				motivo_bloqueo = "Por misión"
			"CONDICIONAL_IF":
				ya_desbloqueado = if_on
				prerrequisito = false
				motivo_bloqueo = "En Sector 2×3"
			"BUCLE_FOR":
				ya_desbloqueado = for_on
				prerrequisito = false
				motivo_bloqueo = "En Sector 3×3"
			"VARIABLES":
				ya_desbloqueado = sector_3x3_on
				prerrequisito = patrulla_on and not sector_3x3_on
				motivo_bloqueo = "Tras Patrulla"
				fn_compra = Callable(self, "_on_button_variables_pressed")
			"TELEMETRIA":
				ya_desbloqueado = telemetria_on
				prerrequisito = variables_completada and not telemetria_on
				motivo_bloqueo = "Tras Variables"
				fn_compra = Callable(self, "_on_button_telemetria_pressed")
			"MINERIA_RAPIDA":
				continue
			"PROTOCOLO_MAESTRO":
				ya_desbloqueado = protocolo_on
				prerrequisito = barrido_completado and not protocolo_on
				motivo_bloqueo = "Tras Barrido"
				fn_compra = Callable(self, "_on_button_protocolo_maestro_pressed")
			"SENSORES_COLOR":
				ya_desbloqueado = mundo != null and bool(mundo.get("mapa_6x6_desbloqueado"))
				prerrequisito = false
				motivo_bloqueo = "En Sector 6×6"
			"NAVEGACION_GPS":
				ya_desbloqueado = mundo != null and bool(mundo.get("mapa_8x8_desbloqueado"))
				prerrequisito = false
				motivo_bloqueo = "En Sector 8×8"
			"REACTOR_SALTO":
				var reactor_on: bool = int(hardware_niveles.get("reactor_salto", 0)) > 0 or "comprar_reactor_salto" in completed
				var sector_8x8_on: bool = mundo != null and bool(mundo.get("mapa_8x8_desbloqueado"))
				ya_desbloqueado = reactor_on
				prerrequisito = sector_8x8_on and protocolo_on and not reactor_on
				motivo_bloqueo = "Requiere 8×8"
				fn_compra = Callable(self, "_on_button_reactor_salto_pressed")

		var mapa_precios_id := {
			"EXPANSION_1": "mapa",
			"EXPANSION_2": "casillas_extra",
			"EXPANSION_3": "mapa_3x3",
			"SECTOR_4X3": "sector_4x3",
			"SECTOR_4X4": "sector_4x4",
			"SECTOR_5X4": "sector_5x4",
			"SECTOR_5X5": "sector_5x5",
			"SECTOR_6X5": "sector_6x5",
			"SECTOR_6X6": "sector_6x6",
			"SECTOR_6X7": "sector_6x7",
			"SECTOR_7X7": "sector_7x7",
			"SECTOR_8X7": "sector_8x7",
			"SECTOR_8X8": "sector_8x8",
			"VARIABLES": "sector_3x3",
			"TELEMETRIA": "telemetria",
			"PROTOCOLO_MAESTRO": "protocolo_maestro",
			"REACTOR_SALTO": "reactor_salto"
		}
		var mapa_codice_id := {
			"BUCLE_WHILE": "bucle_while",
			"CONDICIONAL_IF": "condicional_if",
			"BUCLE_FOR": "bucle_for",
			"VARIABLES": "variable",
			"TELEMETRIA": "telemetria",
			"SECTOR_4X3": "lista",
			"SECTOR_4X4": "funcion",
			"SECTOR_5X4": "funcion",
			"PROTOCOLO_MAESTRO": "protocolo_maestro",
			"SENSORES_COLOR": "sensores_color",
			"NAVEGACION_GPS": "navegacion_gps"
		}
		var clave_precio: String = str(mapa_precios_id.get(item.id, ""))
		var costo_colores: Dictionary = PRECIOS_COLOR.get(clave_precio, {})
		estados_items[item.id] = {
			"title": item.fase,
			"desc": item.desc,
			"cost": item.costo,
			"cost_colors": costo_colores,
			"codice_id": str(mapa_codice_id.get(item.id, "")),
			"unlocked": ya_desbloqueado,
			"prereq": prerrequisito,
			"reason": motivo_bloqueo,
			"fn": fn_compra
		}

	for hw_clave in HARDWARE_CONFIG.keys():
		var cfg: Dictionary = HARDWARE_CONFIG[hw_clave]
		var nivel: int = int(hardware_niveles.get(hw_clave, 0))
		var costos: Array = cfg["costos"]
		var costos_col: Array = cfg.get("costos_colores", [])
		var valores: Array = cfg["valores"]
		var max_nivel: int = costos.size()
		var al_maximo: bool = nivel >= max_nivel
		var valor_actual = valores[mini(nivel, valores.size() - 1)]
		var costo_sig: int = 0 if al_maximo else int(costos[nivel])
		var costo_col_sig: Dictionary = {} if (al_maximo or nivel >= costos_col.size()) else costos_col[nivel]
		estados_items[str(cfg["item_id"])] = {
			"title": "%s (Nv. %d/%d)" % [str(cfg["titulo"]), nivel, max_nivel],
			"desc": str(cfg["desc"]) % valor_actual,
			"cost": costo_sig,
			"cost_colors": costo_col_sig,
			"unlocked": al_maximo,
			"prereq": not al_maximo,
			"reason": "Nivel Máx.",
			"fn": Callable(self, "_comprar_hardware").bind(hw_clave)
		}

	TiendaLayoutScript.renderizar_codemarket(
		grid_mejoras,
		estados_items,
		minerales_nave,
		_tienda_tab_actual,
		_tienda_item_seleccionado,
		func(tab_nueva: String):
			_tienda_tab_actual = tab_nueva
			_renderizar_centro_mejoras(),
		func(id_nuevo: String):
			_tienda_item_seleccionado = id_nuevo
			_renderizar_centro_mejoras(),
		func():
			_renderizar_centro_mejoras(),
		nave_colores,
		func(codice_id: String):
			_abrir_codice_concepto(codice_id)
	)

func intentar_compra(item_id: String, boton: Button, linea_conectora: CanvasItem) -> void:
	# 1. Verificar si ya se compró previamente
	if GestorSintaxis.esta_desbloqueada(item_id):
		print("El ítem ya está desbloqueado.")
		return
		
	# 2. Obtener el costo
	var costo = PRECIOS[item_id]
	
	# 3. Validar saldo
	if minerales_nave >= costo:
		minerales_nave -= costo
		actualizar_contadores()
		
		# 4. Desbloquear en el backend
		GestorSintaxis.desbloquear_sintaxis(item_id)
		
		# 5. Feedback visual en el árbol
		boton.disabled = true
		if linea_conectora != null:
			linea_conectora.modulate = Color(1.0, 0.84, 0.0) 
			
		print(item_id + " adquirido exitosamente.")
		_solicitar_guardado_progreso()
	else:
		print("Minerales insuficientes para comprar: " + item_id)
		if transmision_ada != null:
			transmision_ada.mostrar_mensaje(
				"Minerales insuficientes en la nave. Requiere %d minerales (tienes %d)." % [costo, minerales_nave],
				"error",
				4.0
			)
		
func _puede_pagar_color(cost_dict: Dictionary) -> bool:
	for col in cost_dict.keys():
		if int(nave_colores.get(col, 0)) < int(cost_dict[col]):
			return false
	return true


func _pagar_color(cost_dict: Dictionary) -> void:
	for col in cost_dict.keys():
		var actual: int = int(nave_colores.get(col, 0))
		nave_colores[col] = maxi(0, actual - int(cost_dict[col]))
	minerales_nave = int(nave_colores["verde"]) + int(nave_colores["morado"]) + int(nave_colores["azul"])
	if AudioManager != null:
		AudioManager.reproducir_compra_mejora()


func _texto_costo(cost_dict: Dictionary) -> String:
	var partes: Array[String] = []
	if int(cost_dict.get("verde", 0)) > 0:
		partes.append("%d Verdes" % int(cost_dict["verde"]))
	if int(cost_dict.get("morado", 0)) > 0:
		partes.append("%d Morados" % int(cost_dict["morado"]))
	if int(cost_dict.get("azul", 0)) > 0:
		partes.append("%d Azules" % int(cost_dict["azul"]))
	return ", ".join(partes)


func _abrir_codice_concepto(id_clave: String, solo_primera_vez: bool = false) -> void:
	if panel_archivo == null or id_clave.is_empty():
		return
	if solo_primera_vez:
		if _codice_mostrado_por_id.get(id_clave, false):
			return
		_codice_mostrado_por_id[id_clave] = true
	if panel_tienda != null and panel_tienda.visible:
		panel_tienda.hide()
		if boton_tienda != null:
			boton_tienda.text = "MEJORAS"
			boton_tienda.show()
	if boton_archivo != null:
		boton_archivo.show()
	if boton_tutorial != null:
		boton_tutorial.show()
	if boton_fases != null:
		boton_fases.show()
	if boton_pausa != null:
		boton_pausa.show()
	if panel_codigo != null:
		panel_codigo.hide()
	if panel_archivo.has_method("abrir_concepto"):
		panel_archivo.abrir_concepto(id_clave)
	elif panel_archivo.has_method("abrir"):
		panel_archivo.abrir()


func _sumar_mineral_color(tipo: String, valor: int) -> void:
	var espacio := CAPACIDAD_SPID - minerales_spid
	if espacio <= 0:
		return
	var tipo_norm := tipo if tipo in ["verde", "morado", "azul"] else "verde"
	var agregado := mini(maxi(1, valor), espacio)
	tolva_colores[tipo_norm] = int(tolva_colores.get(tipo_norm, 0)) + agregado
	minerales_spid = mini(minerales_spid + agregado, CAPACIDAD_SPID)
	actualizar_contadores()
	_solicitar_guardado_progreso()


func _sumar_minerales_spid(cantidad: int) -> void:
	_sumar_mineral_color("verde", cantidad)
	
func procesar_transferencia() -> Dictionary:
	if mi_spid == null:
		return _crear_error_comando(
			"ejecucion",
			"No se encontró el spid."
		)

	if minerales_spid == 0:
		return _crear_error_comando(
			"ejecucion",
			"Spid no tiene minerales para transferir."
		)

	var mundo := get_parent()

	if (
		mundo == null
		or not mundo.has_method("spid_esta_en_casilla_transferencia")
	):
		return _crear_error_comando(
			"ejecucion",
			"No se pudo comprobar la casilla de transferencia."
		)

	if not mundo.spid_esta_en_casilla_transferencia(mi_spid):
		return _crear_error_comando(
			"ejecucion",
			"Debes llevar spid a la casilla inicial para transferir."
		)

	var total_tolva_dict := int(tolva_colores.get("verde", 0)) + int(tolva_colores.get("morado", 0)) + int(tolva_colores.get("azul", 0))
	if total_tolva_dict <= 0 and minerales_spid > 0:
		tolva_colores["verde"] = minerales_spid

	var cantidad_transferida := 0
	for col in ["azul", "morado", "verde"]:
		var en_tolva := int(tolva_colores.get(col, 0))
		if en_tolva <= 0:
			continue
		var espacio_col := maxi(0, CAPACIDAD_NAVE - int(nave_colores.get(col, 0)))
		if espacio_col <= 0:
			continue
		var toma := mini(en_tolva, espacio_col)
		var acreditado := mini(espacio_col, maxi(toma, int(round(float(toma) * multiplicador_refinado))))
		tolva_colores[col] = en_tolva - toma
		nave_colores[col] = int(nave_colores.get(col, 0)) + acreditado
		cantidad_transferida += toma

	if cantidad_transferida <= 0:
		return _crear_error_comando(
			"ejecucion",
			"Bodega llena (%d/%d c/u) para los colores cargados. Mejora Bodega de la Nave o filtra por spid.tipo_mineral()." % [CAPACIDAD_NAVE, CAPACIDAD_NAVE]
		)

	minerales_nave = int(nave_colores["verde"]) + int(nave_colores["morado"]) + int(nave_colores["azul"])
	minerales_spid = int(tolva_colores.get("verde", 0)) + int(tolva_colores.get("morado", 0)) + int(tolva_colores.get("azul", 0))

	if mi_spid != null and mi_spid.has_method("animar_transferencia"):
		await mi_spid.animar_transferencia()

	MissionService.registrar_transferencia(cantidad_transferida)

	actualizar_contadores()
	_solicitar_guardado_progreso()

	print(
		"Transferencia completada: ",
		cantidad_transferida,
		" minerales."
	)

	return {
		"ok": true,
		"error_type": "",
		"message": "",
		"minerals_transferred": cantidad_transferida,
		"steps_completed": 0
	}

func _crear_error_comando(
	tipo: String,
	mensaje: String
) -> Dictionary:
	print("Error A.D.A: ", mensaje)

	return {
		"ok": false,
		"error_type": tipo,
		"message": mensaje,
		"steps_completed": 0
	}
	
func _on_button_while_pressed() -> void:
	if GestorSintaxis.esta_desbloqueada("while"):
		transmision_ada.mostrar_mensaje("El módulo Bucle WHILE ya está activo en tu consola.", "completado", 4.0)
		return
	transmision_ada.mostrar_mensaje(
		"El Bucle WHILE se desbloquea al completar la calibración de la Fase 1.",
		"objetivo",
		5.0
	)


func _on_button_for_pressed() -> void:
	if GestorSintaxis.esta_desbloqueada("for"):
		transmision_ada.mostrar_mensaje("El módulo Bucle FOR ya está activo en tu consola.", "completado", 4.0)
		return
	transmision_ada.mostrar_mensaje(
		"El Bucle FOR se instala automáticamente al adquirir CICLO FOR en mejoras.",
		"objetivo",
		5.0
	)


func _on_button_if_pressed() -> void:
	if GestorSintaxis.esta_desbloqueada("if"):
		transmision_ada.mostrar_mensaje("El módulo Condicional IF/ELSE ya está activo en tu consola.", "completado", 4.0)
		return
	transmision_ada.mostrar_mensaje(
		"El Condicional IF/ELSE se instala automáticamente al adquirir +3 CASILLAS en navegación.",
		"objetivo",
		5.0
	)


func _on_button_expansion_1_pressed() -> void:
	var mundo = get_parent()

	if mundo != null and mundo.corredor_1x3_desbloqueado:
		return

	var cost_dict: Dictionary = PRECIOS_COLOR.get("mapa", {"verde": 1})
	if not _puede_pagar_color(cost_dict):
		transmision_ada.mostrar_mensaje(
			"Minerales insuficientes en la nave. Requiere %s." % _texto_costo(cost_dict),
			"error",
			4.0
		)
		return

	if mundo != null and mundo.expandir_corredor_1x3():
		_pagar_color(cost_dict)
		actualizar_contadores()
		actualizar_mejoras_visual()
		MissionService.iniciar_ruta_calibracion()
		_solicitar_guardado_progreso()


func _on_button_expansion_2_pressed() -> void:
	var mundo := get_parent()
	if mundo == null or mundo.casillas_extra_desbloqueadas or not mundo.corredor_1x3_desbloqueado:
		return
	if "ruta_calibracion" not in MissionService.get_completed_missions():
		transmision_ada.mostrar_mensaje("Completa Ruta de calibración antes de comprar el Sector 2x3.", "error")
		return
	if "trabajo_continuo" not in MissionService.get_completed_missions():
		transmision_ada.mostrar_mensaje("Completa Trabajo continuo antes de comprar el Sector 2x3.", "error")
		return
	if "cuota_suministro" not in MissionService.get_completed_missions():
		transmision_ada.mostrar_mensaje("Completa Cuota de suministro antes de comprar el Sector 2x3.", "error")
		return
	if CodeExecutor.ejecutando:
		transmision_ada.mostrar_mensaje("Espera a que termine el programa antes de expandir el mapa.", "error")
		return
	var cost_dict: Dictionary = PRECIOS_COLOR.get("casillas_extra", {"verde": 10})
	if not _puede_pagar_color(cost_dict):
		transmision_ada.mostrar_mensaje("Necesitas %s en la nave antes de comprar." % _texto_costo(cost_dict), "error")
		return
	if mundo.expandir_tres_casillas():
		_pagar_color(cost_dict)
		actualizar_contadores()
		MissionService.registrar_compra_casillas()
		actualizar_mejoras_visual()
		_solicitar_guardado_progreso()
		transmision_ada.mostrar_mensaje(
			"¡Sector 2x3 expandido! Módulo de condicionales IF / ELIF / ELSE instalado en la consola.",
			"completado",
			6.0
		)
		_abrir_codice_concepto("condicional_if", true)


func _on_button_expansion_3_pressed() -> void:
	var mundo := get_parent()
	var ciclo_for_comprado: bool = GestorSintaxis.esta_desbloqueada("for") or ("comprar_mapa_3x3" in MissionService.get_completed_missions())
	if mundo == null or ciclo_for_comprado or not mundo.casillas_extra_desbloqueadas or not ("senales_inciertas" in MissionService.get_completed_missions()):
		return
	if CodeExecutor.ejecutando:
		transmision_ada.mostrar_mensaje("Espera a que termine el programa antes de instalar mejoras.", "error")
		return
	var cost_dict: Dictionary = PRECIOS_COLOR.get("mapa_3x3", {"verde": 18, "morado": 4})
	if not _puede_pagar_color(cost_dict):
		transmision_ada.mostrar_mensaje("Necesitas %s en la nave antes de comprar." % _texto_costo(cost_dict), "error")
		return

	_pagar_color(cost_dict)
	actualizar_contadores()
	MissionService.registrar_compra_mapa_3x3()
	mundo.expandir_mapa_3x3()
	actualizar_mejoras_visual()
	_solicitar_guardado_progreso()
	transmision_ada.mostrar_mensaje(
		"¡Sector 3x3 adquirido! Bucle FOR, range() y operadores lógicos (and / or) instalados en la consola.",
		"completado",
		6.0
	)
	_abrir_codice_concepto("bucle_for", true)


func _on_button_variables_pressed() -> void:
	var mundo := get_parent()
	var sector_3x3_comprado: bool = (
		(mundo != null and mundo.mapa_3x3_desbloqueado)
		or "comprar_sector_3x3" in MissionService.get_completed_missions()
		or "calibracion_variables" in MissionService.get_completed_missions()
		or MissionService.objective_id == "calibracion_variables"
	)
	var patrulla_completada: bool = (
		"patrulla_autonoma" in MissionService.get_completed_missions()
		or (MissionService.objective_id == "patrulla_autonoma" and MissionService.objective_completed)
		or MissionService.objective_id == "comprar_sector_3x3"
	)

	if mundo == null or sector_3x3_comprado or not patrulla_completada:
		return

	if CodeExecutor.ejecutando:
		transmision_ada.mostrar_mensaje("Espera a que termine el programa antes de instalar mejoras.", "error")
		return

	var cost_dict: Dictionary = PRECIOS_COLOR.get("sector_3x3", {"verde": 25, "morado": 8})
	if not _puede_pagar_color(cost_dict):
		transmision_ada.mostrar_mensaje(
			"Minerales insuficientes en la nave. Requiere %s." % _texto_costo(cost_dict),
			"error",
			4.0
		)
		return

	_pagar_color(cost_dict)
	actualizar_contadores()
	MissionService.registrar_compra_sector_3x3()
	mundo.expandir_mapa_3x3()
	actualizar_mejoras_visual()
	_solicitar_guardado_progreso()
	transmision_ada.mostrar_mensaje(
		"¡Sector 3x3 adquirido y variables desbloqueadas! Nuevo depósito disponible al norte.",
		"completado",
		8.0
	)
	_abrir_codice_concepto("variable", true)


func _on_button_telemetria_pressed() -> void:
	var telemetria_comprada: bool = (
		GestorSintaxis.esta_desbloqueada("tamano_mundo")
		or "comprar_telemetria" in MissionService.get_completed_missions()
		or "telemetria_dinamica" in MissionService.get_completed_missions()
		or MissionService.objective_id == "telemetria_dinamica"
	)
	var variables_completada: bool = (
		"calibracion_variables" in MissionService.get_completed_missions()
		or (MissionService.objective_id == "calibracion_variables" and MissionService.objective_completed)
		or MissionService.objective_id == "comprar_telemetria"
	)

	if telemetria_comprada or not variables_completada:
		return

	if CodeExecutor.ejecutando:
		transmision_ada.mostrar_mensaje("Espera a que termine el programa antes de instalar mejoras.", "error")
		return

	var cost_dict: Dictionary = PRECIOS_COLOR.get("telemetria", {"verde": 35, "morado": 12})
	if not _puede_pagar_color(cost_dict):
		transmision_ada.mostrar_mensaje(
			"Minerales insuficientes en la nave. Requiere %s." % _texto_costo(cost_dict),
			"error",
			4.0
		)
		return

	_pagar_color(cost_dict)
	actualizar_contadores()
	MissionService.registrar_compra_telemetria()
	actualizar_mejoras_visual()
	_solicitar_guardado_progreso()
	transmision_ada.mostrar_mensaje(
		"¡Sensor de Telemetría Dinámica instalado! Ya puedes usar 'spid.tamano_mundo()', 'break' y 'continue'.",
		"completado",
		8.0
	)
	_abrir_codice_concepto("telemetria", true)


func _on_button_sector_4x3_pressed() -> void:
	var mundo := get_parent()
	var sector_4x3_comprado: bool = (
		GestorSintaxis.esta_desbloqueada("listas")
		or "comprar_sector_4x3" in MissionService.get_completed_missions()
		or "patrulla_lista" in MissionService.get_completed_missions()
		or MissionService.objective_id == "patrulla_lista"
	)
	var telemetria_completada: bool = (
		"telemetria_dinamica" in MissionService.get_completed_missions()
		or (MissionService.objective_id == "telemetria_dinamica" and MissionService.objective_completed)
		or MissionService.objective_id == "comprar_sector_4x3"
	)

	if mundo == null or sector_4x3_comprado or not telemetria_completada:
		return

	if CodeExecutor.ejecutando:
		transmision_ada.mostrar_mensaje("Espera a que termine el programa antes de instalar mejoras.", "error")
		return

	var cost_dict: Dictionary = PRECIOS_COLOR.get("sector_4x3", {"verde": 50, "morado": 18, "azul": 4})
	if not _puede_pagar_color(cost_dict):
		transmision_ada.mostrar_mensaje(
			"Minerales insuficientes en la nave. Requiere %s." % _texto_costo(cost_dict),
			"error",
			4.0
		)
		return

	_pagar_color(cost_dict)
	actualizar_contadores()
	MissionService.registrar_compra_sector_4x3()
	mundo.expandir_mapa_4x3()
	actualizar_mejoras_visual()
	_solicitar_guardado_progreso()
	transmision_ada.mostrar_mensaje(
		"¡Sector 4x3 adquirido y Listas desbloqueadas!\nEl terreno se expande a 4 de ancho × 3 de largo. Ahora puedes programar con listas [...] y spid.mover().",
		"completado",
		8.0
	)
	_abrir_codice_concepto("lista", true)


func _on_button_sector_4x4_pressed() -> void:
	var mundo := get_parent()
	var sector_4x4_comprado: bool = (
		GestorSintaxis.esta_desbloqueada("def")
		or "comprar_sector_4x4" in MissionService.get_completed_missions()
		or "rutina_funciones" in MissionService.get_completed_missions()
		or MissionService.objective_id == "rutina_funciones"
	)
	var listas_completadas: bool = (
		"barrido_listas_autonomo" in MissionService.get_completed_missions()
		or (MissionService.objective_id == "barrido_listas_autonomo" and MissionService.objective_completed)
		or MissionService.objective_id == "comprar_sector_4x4"
	)

	if mundo == null or sector_4x4_comprado or not listas_completadas:
		return

	if CodeExecutor.ejecutando:
		transmision_ada.mostrar_mensaje("Espera a que termine el programa antes de instalar mejoras.", "error")
		return

	var cost_dict: Dictionary = PRECIOS_COLOR.get("sector_4x4", {"verde": 75, "morado": 28, "azul": 8})
	if not _puede_pagar_color(cost_dict):
		transmision_ada.mostrar_mensaje(
			"Minerales insuficientes en la nave. Requiere %s." % _texto_costo(cost_dict),
			"error",
			4.0
		)
		return

	_pagar_color(cost_dict)
	actualizar_contadores()
	MissionService.registrar_compra_sector_4x4()
	mundo.expandir_mapa_4x4()
	actualizar_mejoras_visual()
	_solicitar_guardado_progreso()
	transmision_ada.mostrar_mensaje(
		"¡Sector 4x4 adquirido y Funciones desbloqueadas!\nEl terreno se expande a 4×4. Ya puedes definir funciones con 'def nombre():' y 'return'.",
		"completado",
		8.0
	)
	_abrir_codice_concepto("funcion", true)


func _on_button_sector_5x4_pressed() -> void:
	var mundo := get_parent()
	var sector_5x4_comprado: bool = (
		GestorSintaxis.esta_desbloqueada("parametros_def")
		or "comprar_sector_5x4" in MissionService.get_completed_missions()
		or "funciones_parametrizadas" in MissionService.get_completed_missions()
		or MissionService.objective_id == "funciones_parametrizadas"
	)
	var funciones_completadas: bool = (
		"rutina_funciones" in MissionService.get_completed_missions()
		or (MissionService.objective_id == "rutina_funciones" and MissionService.objective_completed)
		or MissionService.objective_id == "comprar_sector_5x4"
	)

	if mundo == null or sector_5x4_comprado or not funciones_completadas:
		return

	if CodeExecutor.ejecutando:
		transmision_ada.mostrar_mensaje("Espera a que termine el programa antes de instalar mejoras.", "error")
		return

	var cost_dict: Dictionary = PRECIOS_COLOR.get("sector_5x4", {"verde": 110, "morado": 45, "azul": 14})
	if not _puede_pagar_color(cost_dict):
		transmision_ada.mostrar_mensaje(
			"Minerales insuficientes en la nave. Requiere %s." % _texto_costo(cost_dict),
			"error",
			4.0
		)
		return

	_pagar_color(cost_dict)
	actualizar_contadores()
	MissionService.registrar_compra_sector_5x4()
	mundo.expandir_mapa_5x4()
	actualizar_mejoras_visual()
	_solicitar_guardado_progreso()
	transmision_ada.mostrar_mensaje(
		"¡Sector 5x4 adquirido y Parámetros desbloqueados!\nEl terreno se expande a 5 de ancho × 4 de largo. Ahora puedes definir funciones con parámetros 'def nombre(param):' para crear rutinas configurables.",
		"completado",
		8.0
	)


func _on_button_sector_5x5_pressed() -> void:
	var mundo := get_parent()
	var sector_5x5_comprado: bool = (
		"comprar_sector_5x5" in MissionService.get_completed_missions()
		or "barrido_columnas" in MissionService.get_completed_missions()
		or MissionService.objective_id == "barrido_columnas"
	)
	var parametros_completados: bool = (
		"funciones_parametrizadas" in MissionService.get_completed_missions()
		or (MissionService.objective_id == "funciones_parametrizadas" and MissionService.objective_completed)
		or MissionService.objective_id == "comprar_sector_5x5"
	)

	if mundo == null or sector_5x5_comprado or not parametros_completados:
		return

	if CodeExecutor.ejecutando:
		transmision_ada.mostrar_mensaje("Espera a que termine el programa antes de instalar mejoras.", "error")
		return

	var cost_dict: Dictionary = PRECIOS_COLOR.get("sector_5x5", {"verde": 160, "morado": 70, "azul": 22})
	if not _puede_pagar_color(cost_dict):
		transmision_ada.mostrar_mensaje(
			"Minerales insuficientes en la nave. Requiere %s." % _texto_costo(cost_dict),
			"error",
			4.0
		)
		return

	_pagar_color(cost_dict)
	actualizar_contadores()
	MissionService.registrar_compra_sector_5x5()
	mundo.expandir_mapa_5x5()
	actualizar_mejoras_visual()
	_solicitar_guardado_progreso()
	transmision_ada.mostrar_mensaje(
		"¡Sector 5x5 adquirido!\nEl terreno se expande a cuadrante completo de 5x5 (25 casillas). Ya puedes implementar el barrido sistemático bidimensional por columnas.",
		"completado",
		8.0
	)


func _comprar_expansion_tardia(
	clave_precio: String,
	req_flag: String,
	actual_flag: String,
	fn_expandir: String,
	mision_esperada: String,
	fn_registro_mision: String,
	mensaje_ada: String
) -> void:
	var mundo := get_parent()
	if mundo == null or not bool(mundo.get(req_flag)) or bool(mundo.get(actual_flag)):
		return
	if CodeExecutor.ejecutando:
		if transmision_ada != null:
			transmision_ada.mostrar_mensaje("Espera a que termine el programa antes de instalar mejoras.", "error")
		return
	var cost_dict: Dictionary = PRECIOS_COLOR.get(clave_precio, {})
	if not _puede_pagar_color(cost_dict):
		if transmision_ada != null:
			transmision_ada.mostrar_mensaje("Minerales insuficientes en la nave. Requiere %s." % _texto_costo(cost_dict), "error", 4.0)
		return
	if bool(mundo.call(fn_expandir)):
		_pagar_color(cost_dict)
		actualizar_contadores()
		if MissionService.objective_id == mision_esperada and MissionService.has_method(fn_registro_mision):
			MissionService.call(fn_registro_mision)
		actualizar_mejoras_visual()
		_solicitar_guardado_progreso()
		if transmision_ada != null:
			transmision_ada.mostrar_mensaje(mensaje_ada, "completado", 7.0)


func _on_button_sector_6x5_pressed() -> void:
	_comprar_expansion_tardia(
		"sector_6x5", "mapa_5x5_desbloqueado", "mapa_6x5_desbloqueado",
		"expandir_mapa_6x5", "comprar_sector_6x5", "registrar_compra_sector_6x5",
		"¡Sector 6×5 adquirido! 30 casillas y hasta 7 vetas activas."
	)


func _on_button_sector_6x6_pressed() -> void:
	_comprar_expansion_tardia(
		"sector_6x6", "mapa_6x5_desbloqueado", "mapa_6x6_desbloqueado",
		"expandir_mapa_6x6", "comprar_sector_6x6", "registrar_compra_sector_6x6",
		"¡Sector 6×6 adquirido! 36 casillas, hasta 8 vetas activas y 30% de minerales azules."
	)


func _on_button_sector_6x7_pressed() -> void:
	_comprar_expansion_tardia(
		"sector_6x7", "mapa_6x6_desbloqueado", "mapa_6x7_desbloqueado",
		"expandir_mapa_6x7", "comprar_sector_6x7", "registrar_compra_sector_6x7",
		"¡Sector 6×7 adquirido! 42 casillas y hasta 9 vetas activas."
	)


func _on_button_sector_7x7_pressed() -> void:
	_comprar_expansion_tardia(
		"sector_7x7", "mapa_6x7_desbloqueado", "mapa_7x7_desbloqueado",
		"expandir_mapa_7x7", "comprar_sector_7x7", "registrar_compra_sector_7x7",
		"¡Sector 7×7 adquirido! 49 casillas y hasta 10 vetas activas."
	)


func _on_button_sector_8x7_pressed() -> void:
	_comprar_expansion_tardia(
		"sector_8x7", "mapa_7x7_desbloqueado", "mapa_8x7_desbloqueado",
		"expandir_mapa_8x7", "comprar_sector_8x7", "registrar_compra_sector_8x7",
		"¡Sector 8×7 adquirido! 56 casillas y hasta 11 vetas activas."
	)


func _on_button_sector_8x8_pressed() -> void:
	_comprar_expansion_tardia(
		"sector_8x8", "mapa_8x7_desbloqueado", "mapa_8x8_desbloqueado",
		"expandir_mapa_8x8", "comprar_sector_8x8", "registrar_compra_sector_8x8",
		"¡Megacuadrante 8×8 adquirido! 64 casillas y hasta 12 vetas simultáneas."
	)


func _on_button_reactor_salto_pressed() -> void:
	var mundo := get_parent()
	var ya_reactor := int(hardware_niveles.get("reactor_salto", 0)) > 0
	if ya_reactor or mundo == null or not bool(mundo.get("mapa_8x8_desbloqueado")):
		return
	if CodeExecutor.ejecutando:
		if transmision_ada != null:
			transmision_ada.mostrar_mensaje("Espera a que termine el programa antes de instalar el Reactor.", "error")
		return
	var cost_dict: Dictionary = PRECIOS_COLOR.get("reactor_salto", {"verde": 900, "morado": 400, "azul": 180})
	if not _puede_pagar_color(cost_dict):
		if transmision_ada != null:
			transmision_ada.mostrar_mensaje("Minerales insuficientes en la nave. Requiere %s." % _texto_costo(cost_dict), "error", 4.0)
		return
	_pagar_color(cost_dict)
	hardware_niveles["reactor_salto"] = 1
	actualizar_contadores()
	MissionService.registrar_compra_reactor_salto()
	actualizar_mejoras_visual()
	_solicitar_guardado_progreso()
	if transmision_ada != null:
		transmision_ada.mostrar_mensaje(
			"¡Reactor de Salto instalado en la Nave Nodriza!\nÚltima misión: ejecuta tu algoritmo autónomo en el Sector 8×8 (25 minerales) para encender los motores y despegar.",
			"completado",
			10.0
		)


func _on_button_protocolo_maestro_pressed() -> void:
	var protocolo_comprado: bool = (
		GestorSintaxis.esta_desbloqueada("tiene_espacio")
		or "comprar_protocolo_maestro" in MissionService.get_completed_missions()
		or "protocolo_maestro" in MissionService.get_completed_missions()
		or MissionService.objective_id == "protocolo_maestro"
	)
	var barrido_completado: bool = (
		"barrido_columnas" in MissionService.get_completed_missions()
		or (MissionService.objective_id == "barrido_columnas" and MissionService.objective_completed)
		or MissionService.objective_id == "comprar_protocolo_maestro"
	)

	if protocolo_comprado or not barrido_completado:
		return

	if CodeExecutor.ejecutando:
		transmision_ada.mostrar_mensaje("Espera a que termine el programa antes de instalar mejoras.", "error")
		return

	var cost_dict: Dictionary = PRECIOS_COLOR.get("protocolo_maestro", {"verde": 220, "morado": 95, "azul": 35})
	if not _puede_pagar_color(cost_dict):
		transmision_ada.mostrar_mensaje(
			"Minerales insuficientes en la nave. Requiere %s." % _texto_costo(cost_dict),
			"error",
			4.0
		)
		return

	_pagar_color(cost_dict)
	actualizar_contadores()
	MissionService.registrar_compra_protocolo_maestro()
	actualizar_mejoras_visual()
	_solicitar_guardado_progreso()
	transmision_ada.mostrar_mensaje(
		"¡Protocolo Maestro desbloqueado!\nSensor de tolva 'spid.tiene_espacio()' en línea. Despliega la automatización total de cuadrante 5x5.",
		"completado",
		8.0
	)
	_abrir_codice_concepto("protocolo_maestro", true)


func _comprar_hardware(clave: String) -> void:
	if not HARDWARE_CONFIG.has(clave):
		return
	var cfg: Dictionary = HARDWARE_CONFIG[clave]
	var nivel: int = int(hardware_niveles.get(clave, 0))
	var costos: Array = cfg["costos"]
	if nivel >= costos.size():
		return
	var costos_col: Array = cfg.get("costos_colores", [])
	var cost_dict: Dictionary = costos_col[nivel] if nivel < costos_col.size() else {"verde": int(costos[nivel])}
	if not _puede_pagar_color(cost_dict):
		if transmision_ada != null:
			transmision_ada.mostrar_mensaje(
				"Minerales insuficientes en la nave. Requiere %s." % _texto_costo(cost_dict),
				"error",
				4.0
			)
		return
	_pagar_color(cost_dict)
	hardware_niveles[clave] = nivel + 1
	_aplicar_efectos_hardware()
	actualizar_contadores()
	actualizar_mejoras_visual()
	_solicitar_guardado_progreso()
	if transmision_ada != null:
		transmision_ada.mostrar_mensaje(
			"¡%s mejorado a Nivel %d!" % [str(cfg["titulo"]), nivel + 1],
			"completado",
			5.0
		)


func _on_button_mineria_pressed() -> void:
	_comprar_hardware("drill_speed")
	
func _resaltar_linea(numero_1based: int) -> void:
	if caja_codigo == null:
		return
	var idx := numero_1based - 1
	if idx < 0 or idx >= caja_codigo.get_line_count():
		return
	if linea_actual_resaltada >= 0 and linea_actual_resaltada < caja_codigo.get_line_count():
		caja_codigo.set_line_background_color(linea_actual_resaltada, COLOR_LINEA_NORMAL)
	caja_codigo.set_line_background_color(idx, COLOR_LINEA_ACTIVA)
	linea_actual_resaltada = idx
	caja_codigo.set_caret_line(idx)
	caja_codigo.center_viewport_to_caret()


func _limpiar_resaltado_lineas() -> void:
	if caja_codigo == null:
		return
	for i in range(caja_codigo.get_line_count()):
		caja_codigo.set_line_background_color(i, COLOR_LINEA_NORMAL)
	linea_actual_resaltada = -1


func _resaltar_linea_error(numero_1based: int) -> void:
	if caja_codigo == null:
		return
	var idx := numero_1based - 1
	if idx >= 0 and idx < caja_codigo.get_line_count():
		caja_codigo.set_line_background_color(idx, COLOR_LINEA_ERROR)
		caja_codigo.set_caret_line(idx)
		caja_codigo.center_viewport_to_caret()


func _on_linea_iniciada(numero: int, contenido: String) -> void:
	print("Ejecutando línea ", numero, ": ", contenido)
	_resaltar_linea(numero)


func _on_linea_finalizada(_numero: int, _contenido: String) -> void:
	pass


func _on_paso_esperando(numero: int, _contenido: String) -> void:
	_resaltar_linea(numero)


func _on_error_detectado(error: Dictionary) -> void:
	var num_linea := int(error.get("line", 0))
	_resaltar_linea_error(num_linea)
	if AudioManager != null:
		AudioManager.reproducir_error_codigo()
	print(
		"Error en línea ",
		num_linea,
		": ",
		error.get("message", "Error desconocido")
	)
	transmision_ada.mostrar_mensaje(
		"Detecté un problema en la instrucción: " +
		str(error.get("message", "Error desconocido")),
		"error",
		8.0
	)


func _on_ejecucion_finalizada(resultado: Dictionary) -> void:
	_actualizar_estado_botones_ejecucion(false)
	if resultado.get("success", false):
		_limpiar_resaltado_lineas()
	print("Resultado de ejecución: ", resultado)
	actualizar_panel_mision(resultado)

	if (
		MissionService.objective_completed
		and MissionService.objective_id in [
			"ruta_calibracion",
			"trabajo_continuo",
			"cuota_suministro",
			"ciclo_autonomo",
			"exploracion_3x3",
			"ciclo_recoleccion",
			"patrulla_autonoma",
			"calibracion_variables",
			"telemetria_dinamica",
			"patrulla_lista",
			"barrido_listas_autonomo",
			"rutina_funciones",
			"funciones_parametrizadas",
			"barrido_columnas",
			"protocolo_maestro"
		]
	):
		await get_tree().create_timer(3.0).timeout
		MissionService.preparar_mision_expansion()
		actualizar_mejoras_visual()
		_solicitar_guardado_progreso()

func _on_progreso_ejecucion(resultado: Dictionary) -> void:
	actualizar_panel_mision(resultado)


func _on_objetivo_actualizado(_mision_id: String, objetivo: String) -> void:
	actualizar_panel_mision()
	_animar_nueva_mision()
	var nueva_fase := _obtener_fase_actual()
	if nueva_fase != ultima_fase_registrada:
		ultima_fase_registrada = nueva_fase
		_verificar_y_mostrar_tutorial_fase(nueva_fase)
	if _conservar_aviso_senales:
		_conservar_aviso_senales = false
		if _mision_id == "comprar_mapa_3x3":
			return
	if _interfaz_inicializada and not MissionService.objective_completed and not objetivo.is_empty():
		transmision_ada.mostrar_mensaje(objetivo, "progreso", 12.0)


func _on_mision_completada(mision_id: String) -> void:
	label_estado_mision.text = "● COMPLETADA"
	_animar_mision_completada()
	if AudioManager != null:
		AudioManager.reproducir_mision_completada()
	match mision_id:
		"recolectar_primer_mineral":
			transmision_ada.mostrar_mensaje(
				"Excelente trabajo. Muestra recibida y almacenada. " +
				"Completaste la primera mision utilizando los metodos " +
				"minar y transferir.",
				"completado",
				10.0
			)

		"ruta_calibracion":
			transmision_ada.mostrar_mensaje(
				"Ruta calibrada. Excelente trabajo, unidad Spid.\n" +
				"Ahora activamos el Bucle While para automatizar un ciclo de suministro continuo.",
				"completado",
				15.0
			)

		"trabajo_continuo":
			transmision_ada.mostrar_mensaje(
				"¡Ciclo de suministro completado!\n" +
				"Has dominado la automatización con bucle while.\n" +
				"Próximo paso: Adquiere +3 CASILLAS en Mejoras para expandir el terreno a 2x3.",
				"completado",
				15.0
			)

		"comprar_casillas":
			transmision_ada.mostrar_mensaje(
				"¡Sector 2x3 desbloqueado!\n" +
				"El terreno se ha expandido con dos depósitos de mineral.\n" +
				"Próximo paso: Adquiere el CONDICIONAL IF en Mejoras para evaluar casillas antes de minar.",
				"completado",
				15.0
			)
		"compra_temprana_casillas":
			transmision_ada.mostrar_mensaje(
				"¡Sector 2x3 adquirido!\n" +
				"Has sumado 3 casillas al mapa. Módulo Condicional IF disponible en Mejoras.",
				"progreso",
				10.0
			)
		"ciclo_recoleccion":
			var msg_for := (
				"¡Circuito de recolección completado con éxito!\n" +
				"Has dominado el uso de range() y el bucle for en el sector 2x3.\n" +
				"Nueva misión: EL SPID AUTÓNOMO (Fase 4.5).\n" +
				"Enlaza tu circuito en 'while True:' con 'if spid.hay_mineral():' para una operación 100% desatendida."
			)
			transmision_ada.mostrar_mensaje(msg_for, "completado", 15.0)
		"patrulla_autonoma":
			var msg_auto := (
				"¡Protocolo autónomo verificado! Has creado tu primer Spid 100% Desatendido.\n" +
				"Spid operó continuamente combinando while, for y sensores condicionales.\n" +
				"Próximo objetivo: reúne 10 minerales y adquiere el SECTOR 3X3 en el Centro de Mejoras."
			)
			transmision_ada.mostrar_mensaje(msg_auto, "completado", 15.0)
		"comprar_sector_3x3":
			transmision_ada.mostrar_mensaje(
				"¡Sector 3x3 y Variables desbloqueados!\n" +
				"El terreno se expande a 3x3. Ya puedes declarar variables y parametrizar las órdenes del Spid.\n" +
				"Nueva misión: CALIBRACIÓN CON VARIABLES.",
				"completado",
				15.0
			)
		"calibracion_variables":
			var msg_vars := (
				"¡Calibración de variables completada!\n" +
				"Has parametrizado con éxito la distancia y el bucle usando variables.\n" +
				"Próximo objetivo: reúne 10 minerales y adquiere TELEMETRÍA DINÁMICA en el Centro de Mejoras."
			)
			transmision_ada.mostrar_mensaje(msg_vars, "completado", 15.0)
		"comprar_telemetria":
			transmision_ada.mostrar_mensaje(
				"¡Sensor de Telemetría Dinámica instalado en el Spid!\n" +
				"Ahora puedes invocar 'spid.tamano_mundo()' para leer las dimensiones del cuadrante en tiempo real.\n" +
				"Nueva misión: TELEMETRÍA DINÁMICA.",
				"completado",
				15.0
			)
		"telemetria_dinamica":
			var msg_telemetria := (
				"¡Telemetría dinámica verificada con éxito!\n" +
				"Spid calculó las dimensiones del entorno usando 'spid.tamano_mundo()' y parametrizó sus movimientos.\n" +
				"Próximo objetivo: reúne 15 minerales y adquiere SECTOR 4X3 en Mejoras para desbloquear el módulo de Listas."
			)
			transmision_ada.mostrar_mensaje(msg_telemetria, "completado", 15.0)
		"comprar_sector_4x3":
			transmision_ada.mostrar_mensaje(
				"¡Sector 4x3 y Listas desbloqueados!\n" +
				"El terreno se expande a 4 de ancho × 3 de largo. Ya puedes definir listas y recorrerlas con spid.mover().\n" +
				"Nueva misión: PATRULLA CON LISTAS.",
				"completado",
				15.0
			)
		"patrulla_lista":
			var msg_lista := (
				"¡Patrulla con listas ejecutada con éxito!\n" +
				"Has recorrido el sector 4x3 utilizando una lista de rutas y spid.mover().\n" +
				"Nueva misión: EL BARRIDO AUTÓNOMO CON LISTAS."
			)
			transmision_ada.mostrar_mensaje(msg_lista, "completado", 15.0)
		"barrido_listas_autonomo":
			var msg_barrido := (
				"¡Barrido autónomo completado con éxito!\n" +
				"Has integrado listas, bucles continuos y sensores para limpiar el Sector 4x3 de forma 100% desatendida.\n" +
				"Próximo objetivo: reúne 20 minerales y adquiere SECTOR 4X4 en Mejoras para desbloquear el módulo de Funciones (def)."
			)
			transmision_ada.mostrar_mensaje(msg_barrido, "completado", 15.0)
		"comprar_sector_4x4":
			transmision_ada.mostrar_mensaje(
				"¡Sector 4x4 y Funciones desbloqueados!\n" +
				"El terreno se expande a 4 de ancho × 4 de largo. Ya puedes definir tus propias funciones con 'def nombre():' para modularizar tu código.\n" +
				"Nueva misión: RUTINAS MODULARES CON FUNCIONES.",
				"completado",
				15.0
			)
		"rutina_funciones":
			var msg_func := (
				"¡Rutina modular con funciones completada con éxito!\n" +
				"Has estructurado tu código definiendo e invocando funciones propias en Python.\n" +
				"Próximo objetivo: reúne 25 minerales y adquiere SECTOR 5X4 en Mejoras para habilitar funciones con parámetros."
			)
			transmision_ada.mostrar_mensaje(msg_func, "completado", 15.0)
		"comprar_sector_5x4":
			transmision_ada.mostrar_mensaje(
				"¡Sector 5x4 y Parámetros desbloqueados!\n" +
				"El terreno se expande a 5 de ancho × 4 de largo. Ya puedes definir tus propias funciones con parámetros 'def nombre(param):' para modularizar y parametrizar tus rutinas.\n" +
				"Nueva misión: FUNCIONES CON PARÁMETROS.",
				"completado",
				15.0
			)
		"funciones_parametrizadas":
			var msg_param := (
				"¡Misión con funciones parametrizadas completada con éxito!\n" +
				"Has creado funciones reutilizables que aceptan argumentos dinámicos y coordinado a Spid en el Sector 5x4.\n" +
				"Próximo objetivo: reúne 30 minerales y adquiere SECTOR 5X5 en Mejoras para expandir a cuadrante completo y aprender barrido por columnas."
			)
			transmision_ada.mostrar_mensaje(msg_param, "completado", 15.0)
		"comprar_sector_5x5":
			transmision_ada.mostrar_mensaje(
				"¡Sector 5x5 desbloqueado!\n" +
				"El terreno se expande a 5 de ancho × 5 de largo (25 casillas). Es momento de abandonar la patrulla perimetral e implementar un barrido sistemático bidimensional.\n" +
				"Nueva misión: BARRIDO POR COLUMNAS.",
				"completado",
				15.0
			)
		"barrido_columnas":
			var msg_barrido_col := (
				"¡Barrido por columnas completado con éxito!\n" +
				"Has cubierto sistemáticamente el interior del cuadrante 5x5 subiendo y bajando columnas con funciones modulares.\n" +
				"Próximo objetivo: reúne 35 minerales y adquiere PROTOCOLO MAESTRO en Mejoras para desbloquear el sensor de tolva y la gran misión final de SpidoCode."
			)
			transmision_ada.mostrar_mensaje(msg_barrido_col, "completado", 15.0)
		"comprar_protocolo_maestro":
			transmision_ada.mostrar_mensaje(
				"¡Protocolo Maestro y Sensor de Tolva adquiridos!\n" +
				"Spid ahora cuenta con 'spid.tiene_espacio()' para monitorear su carga en tiempo real.\n" +
				"Misión final: PROTOCOLO MAESTRO SPIDO.",
				"completado",
				15.0
			)
		"protocolo_maestro":
			var msg_proto := (
				"¡Protocolo Maestro en 5×5 completado!\n" +
				"Tu robot ya opera de forma autónoma con funciones y sensores.\n" +
				"Siguiente etapa: reúne 230 Verdes, 100 Morados y 35 Azules para adquirir SECTOR 6×5 en Terreno."
			)
			transmision_ada.mostrar_mensaje(msg_proto, "completado", 15.0)
		"comprar_sector_6x5":
			transmision_ada.mostrar_mensaje(
				"¡Sector 6×5 desbloqueado!\n30 casillas y 7 vetas activas. Siguiente paso: reúne 320 Verdes, 140 Morados y 55 Azules para adquirir SECTOR 6×6 en Terreno.",
				"completado",
				14.0
			)
		"comprar_sector_6x6":
			transmision_ada.mostrar_mensaje(
				"¡Sector 6×6 desbloqueado!\n36 casillas y hasta 8 vetas activas. Demuestra logística de 3 colores entregando 20 minerales en una sola ejecución autónoma.",
				"completado",
				14.0
			)
		"cuota_industrial_6x6":
			transmision_ada.mostrar_mensaje(
				"¡Cuota industrial 6×6 superada!\nSiguiente paso: reúne 430 Verdes, 190 Morados y 80 Azules para adquirir SECTOR 6×7 en Terreno.",
				"completado",
				14.0
			)
		"comprar_sector_6x7":
			transmision_ada.mostrar_mensaje(
				"¡Sector 6×7 desbloqueado!\n42 casillas y 9 vetas activas. Siguiente paso: reúne 560 Verdes, 250 Morados y 110 Azules para adquirir SECTOR 7×7 en Terreno.",
				"completado",
				14.0
			)
		"comprar_sector_7x7":
			transmision_ada.mostrar_mensaje(
				"¡Sector 7×7 desbloqueado!\n49 casillas y 10 vetas activas. Siguiente paso: reúne 700 Verdes, 320 Morados y 145 Azules para adquirir SECTOR 8×7 en Terreno.",
				"completado",
				14.0
			)
		"comprar_sector_8x7":
			transmision_ada.mostrar_mensaje(
				"¡Sector 8×7 desbloqueado!\n56 casillas y 11 vetas activas. Última expansión: reúne 850 Verdes, 390 Morados y 185 Azules para adquirir el Megacuadrante SECTOR 8×8.",
				"completado",
				14.0
			)
		"comprar_sector_8x8":
			transmision_ada.mostrar_mensaje(
				"¡Megacuadrante 8×8 adquirido!\n64 casillas activas. Reúne 1100 Verdes, 500 Morados y 240 Azules para instalar el REACTOR DE SALTO en Hardware.",
				"completado",
				15.0
			)
		"comprar_reactor_salto":
			transmision_ada.mostrar_mensaje(
				"¡Reactor de Salto instalado!\nPrueba final: ejecuta un algoritmo autónomo en 8×8 ('while' + 'def' + 'spid.tiene_espacio()') entregando 25 minerales para iniciar el despegue.",
				"completado",
				15.0
			)
		"encendido_reactor":
			transmision_ada.mostrar_mensaje(
				"¡REACTOR CARGADO AL 100%! Iniciando secuencia de ignición y despegue de la Nave Nodriza...",
				"completado",
				8.0
			)
		"comprar_if":
			transmision_ada.mostrar_mensaje(
				"¡Módulo Condicional IF instalado!\n" +
				"Sensores de análisis listos en el spid.\n" +
				"Nueva misión: SEÑALES INCIERTAS.\n" +
				"Usa 'if spid.hay_mineral():' para evaluar casillas antes de minar.",
				"progreso",
				12.0
			)
		"compra_temprana_if":
			transmision_ada.mostrar_mensaje(
				"¡Módulo Condicional IF adquirido!\n" +
				"Sintaxis y sensores listos. Se activarán en tu misión " +
				"cuando completes tus tareas de calibración actuales.",
				"progreso",
				10.0
			)
		"senales_inciertas":
			_conservar_aviso_senales = true
			var msg_if := (
				"¡Lecturas confirmadas! Has dominado el condicional IF/ELSE y la lectura de sensores.\n" +
				"Spid ahora toma decisiones lógicas y ejecuta rutas alternativas ante la incertidumbre.\n" +
				"Conocimiento desbloqueado: CONDICIONAL IF / ELSE.\n" +
				"Próximo objetivo: reúne 20 minerales para adquirir el SECTOR 3X3 en Mejoras y desbloquear el BUCLE FOR."
			)
			transmision_ada.mostrar_mensaje(msg_if, "completado", 15.0)
		"comprar_while":
			transmision_ada.mostrar_mensaje(
				"¡Módulo Bucle WHILE instalado!\n" +
				"Capacidad de iteración condicional en línea.\n" +
				"Nueva misión: CICLO AUTÓNOMO.\n" +
				"Usa 'while spid.tiene_espacio():' para patrullar y extraer de forma continua.",
				"progreso",
				12.0
			)
		"compra_temprana_while":
			transmision_ada.mostrar_mensaje(
				"¡Módulo Bucle WHILE adquirido!\n" +
				"Registrado en la nave. Completa tus misiones previas " +
				"para iniciar los ejercicios de autonomía.",
				"progreso",
				10.0
			)
		"ciclo_autonomo":
			var msg_auto := (
				"¡Autonomía completada! Has programado un bucle while que toma decisiones en tiempo real.\n" +
				"Spid ahora sabe cuándo continuar y cuándo volver a la base según sus sensores.\n" +
				"Conocimiento desbloqueado: BUCLE WHILE.\n"
			)
			var mundo_node := get_parent()
			var map_t: int = mundo_node.get_map_tier() if mundo_node != null else 0
			if map_t >= 3 or "comprar_mapa_3x3" in MissionService.get_completed_missions():
				msg_auto += "Como ya adquiriste el Sector 3x3, ¡se activa la misión BARRIDO DE CUADRANTE!"
			else:
				msg_auto += "Próximo paso: Adquiere el SECTOR 3X3 en el Centro de Mejoras."
			transmision_ada.mostrar_mensaje(msg_auto, "completado", 16.0)
		"comprar_mapa_3x3":
			transmision_ada.mostrar_mensaje(
				"¡Sector 3x3 adquirido!\n" +
				"El área de operaciones se ha expandido a un cuadrante de 9 casillas.\n" +
				"Nueva misión: BARRIDO DE CUADRANTE.\n" +
				"Combina bucles y sensores condicionales para prospectar el sector completo.",
				"completado",
				12.0
			)
		"compra_temprana_3x3":
			transmision_ada.mostrar_mensaje(
				"¡Sector 3x3 adquirido!\n" +
				"El terreno ampliado ya está disponible. Continúa con tus misiones " +
				"actuales para desbloquear la expedición a este cuadrante.",
				"progreso",
				10.0
			)
		"exploracion_3x3":
			transmision_ada.mostrar_mensaje(
				"¡Barrido de cuadrante completado!\n" +
				"Has recolectado y transferido los 3 minerales requeridos del sector 3x3.\n" +
				"Excelente trabajo, unidad Spid.",
				"completado",
				16.0
			)
		"camino_largo":
			transmision_ada.mostrar_mensaje(
				"¡Misión Camino Largo completada!\n" +
				"Has optimizado las trayectorias dspid mediante parámetros numéricos.\n" +
				"Conocimiento desbloqueado: PARÁMETROS.\n" +
				"¡Se activa la Misión 13: VARIABLES DINÁMICAS!",
				"completado",
				15.0
			)
		"retorno_base":
			transmision_ada.mostrar_mensaje(
				"¡Retorno autónomo completado!\n" +
				"Spid utilizó la condición 'not' para detectar su llegada a la base.\n" +
				"¡Se activa la misión VARIABLES DINÁMICAS!",
				"completado",
				14.0
			)
		"variables":
			transmision_ada.mostrar_mensaje(
				"¡Variables dinámicas dominadas!\n" +
				"Has asignado y reutilizado valores en memoria para controlar la navegación y la repetición del spid.\n" +
				"Conocimiento desbloqueado: VARIABLES.\n" +
				"¡Excelente avance en tu formación de programador de robótica espacial!",
				"completado",
				16.0
			)
		_:
			transmision_ada.mostrar_mensaje(
				"Mision completada correctamente.",
				"completado",
				8.0
			)
	# Guarda después de que MissionService marque la misión como completada.
	actualizar_mejoras_visual()
	_solicitar_guardado_progreso()

func _on_conocimiento_desbloqueado(conocimiento_id: String) -> void:
	var nombre_concepto := conocimiento_id.replace("_", " ").to_upper()
	transmision_ada.mostrar_mensaje(
		"Nuevo conocimiento registrado: %s.\n\n" % nombre_concepto +
		"Revisa el Códice de A.D.A. para conocer sus posibilidades " +
		"antes de utilizarlo en tus próximas misiones.",
		"progreso",
		10.0
	)

func actualizar_panel_mision(_resultado: Dictionary = {}) -> void:
	if label_mision == null:
		return
	var mision_id := MissionService.objective_id
	label_mision.text = mision_id.replace("_", " ").to_upper()
	label_objetivo_mision.text = _get_objetivo_panel(mision_id)

	if MissionService.objective_completed:
		label_estado_mision.text = "● COMPLETADA"
	else:
		label_estado_mision.text = "● EN CURSO"

	_actualizar_progreso_fase_ui()
	_ajustar_layout_panel_mision()


func _ajustar_layout_panel_mision() -> void:
	if panel_mision == null or label_objetivo_mision == null or label_estado_mision == null:
		return

	var margen_x: float = 16.0
	var ancho_disponible: float = panel_mision.size.x - (margen_x * 2.0)
	label_objetivo_mision.size.x = ancho_disponible

	var lineas: int = label_objetivo_mision.get_line_count()
	var alto_linea: float = label_objetivo_mision.get_line_height()
	if alto_linea <= 0.0:
		alto_linea = 20.0

	var texto_len: int = label_objetivo_mision.text.length()
	var lineas_estimadas: int = int(ceil(float(texto_len) / 40.0))
	var lineas_reales: int = maxi(lineas, lineas_estimadas)
	var altura_objetivo: float = maxf(float(lineas_reales) * (alto_linea + 2.0), 32.0)
	label_objetivo_mision.size.y = altura_objetivo

	var y_estado: float = label_objetivo_mision.position.y + altura_objetivo + 10.0
	label_estado_mision.position.y = y_estado

	if barra_progreso_fase != null:
		var y_barra: float = y_estado + 26.0
		barra_progreso_fase.position.y = y_barra
		barra_progreso_fase.size.x = ancho_disponible

		if label_progreso_fase != null:
			var y_label_progreso: float = y_barra + barra_progreso_fase.size.y + 8.0
			label_progreso_fase.position.y = y_label_progreso
			label_progreso_fase.size.x = ancho_disponible

			var alto_minimo_panel: float = y_label_progreso + label_progreso_fase.size.y + 16.0
			panel_mision.size.y = maxf(alto_minimo_panel, 240.0)


func _actualizar_progreso_fase_ui() -> void:
	var fase := _obtener_fase_actual()
	var info: Dictionary = INFO_FASES.get(fase, {
		"nombre": "MODO AUTÓNOMO",
		"subtitulo": "Operación Desatendida",
		"progreso_pct": 100
	})

	if label_titulo_mision != null:
		if fase <= 4:
			label_titulo_mision.text = "FASE %d: %s" % [fase, info.get("nombre", "")]
		else:
			label_titulo_mision.text = "MODO AUTÓNOMO"

	if barra_progreso_fase != null:
		var pct: float = float(info.get("progreso_pct", 0))
		if MissionService.objective_completed and fase < 4:
			pct += 10.0
		barra_progreso_fase.value = clampf(pct, 0.0, 100.0)

	if label_progreso_fase != null:
		if fase <= 4:
			var pct_int := int(info.get("progreso_pct", 0))
			label_progreso_fase.text = "FASE %d/4 // %s (%d%%)" % [
				fase,
				info.get("subtitulo", info.get("nombre", "")),
				pct_int
			]
		else:
			label_progreso_fase.text = "ENTRENAMIENTO BÁSICO COMPLETADO (100%)"

func _animar_nueva_mision() -> void:
	if panel_mision == null:
		return
	panel_mision_visible = true
	if boton_fases != null:
		boton_fases.text = "FASES  ▲"
	panel_mision.show()
	var posicion_final := posicion_panel_mision
	panel_mision.position = posicion_final + Vector2(-18.0, 0.0)
	panel_mision.modulate.a = 0.0
	var tween := create_tween().set_parallel(true)
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(panel_mision, "position", posicion_final, 0.35)
	tween.tween_property(panel_mision, "modulate:a", 1.0, 0.35)

func _animar_mision_completada() -> void:
	if panel_mision == null:
		return
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(panel_mision, "modulate", Color(0.65, 1.0, 0.9, 1.0), 0.18)
	tween.tween_property(panel_mision, "modulate", Color.WHITE, 0.45)

func _get_objetivo_panel(mision_id: String) -> String:
	match mision_id:
		"recolectar_primer_mineral":
			return "Muestra mineral detectada bajo el Spid. Mina el terreno y transfiere la carga a la nave."
		"ruta_calibracion":
			return "Yacimiento detectado al norte. Avanza hacia él, mina el mineral y regresa a la nave para transferirlo."
		"trabajo_continuo":
			return "La veta se regenera al norte. Enlaza tu ruta en un ciclo infinito ('while True:') para minar y suministrar sin parar."
		"cuota_suministro":
			return "La nave necesita recursos. Automatiza el ciclo de minado con una condición de parada hasta reunir 10 minerales."
		"comprar_casillas":
			return "Cuota de minerales alcanzada. Abre Mejoras e instala [+3 CASILLAS] para ampliar el terreno."
		"senales_inciertas":
			return "Apariciones impredecibles en el sector 2x3. Recorre las casillas y usa 'if' para comprobar si hay mineral antes de minar."
		"comprar_mapa_3x3":
			return "Reúne 20 minerales en la nave y desbloquea el CICLO FOR en Mejoras para instalar el módulo BUCLE FOR."
		"ciclo_recoleccion":
			return "Circuito 2x3: usa 'for vuelta in range(3):' para recorrer los depósitos y transferir a la nave."
		"patrulla_autonoma":
			return "Operación continua: combina 'while True:', 'for' e 'if spid.hay_mineral():' para una patrulla 100% desatendida."
		"comprar_sector_3x3":
			return "Spid autónomo completado. Reúne 10 minerales y adquiere SECTOR 3X3 en Mejoras para ampliar el terreno a 3x3 y programar con variables."
		"calibracion_variables":
			return "Sector 3x3 activo. Declara variables ('vueltas = 2', 'pasos = 1') y úsalas en el bucle 'for' y 'spid.norte(pasos)'."
		"comprar_telemetria":
			return "Reúne 10 minerales en la nave y adquiere TELEMETRÍA DINÁMICA en el Centro de Mejoras para censar el sector."
		"telemetria_dinamica":
			return "Consulta 'limite = spid.tamano_mundo()' y usa 'spid.norte(limite - 1)' en bucle continuo hasta entregar 3 minerales."
		"comprar_sector_4x3":
			return "Reúne 15 minerales y adquiere SECTOR 4X3 en Mejoras para expandir a 4 de ancho y programar con listas."
		"patrulla_lista":
			return "Sector 4x3 activo: define tu circuito en una lista 'ruta = [...]', recórrela con 'for d in ruta: spid.mover(d)' y entrega 3 minerales."
		"barrido_listas_autonomo":
			return "Sector 4x3: integra 'while True:', tu lista de ruta, 'spid.mover()' y sensores para transferir 3 minerales de forma continua."
		"comprar_sector_4x4":
			return "Reúne 20 minerales y adquiere SECTOR 4X4 en Mejoras para expandir a 4 de largo y programar con funciones (def)."
		"rutina_funciones":
			return "Sector 4x4 activo: define una rutina modular con 'def nombre():', invócala en tu bucle y entrega 4 minerales a la nave."
		"comprar_sector_5x4":
			return "Reúne 25 minerales y adquiere SECTOR 5X4 en Mejoras para expandir a 5 de ancho y programar funciones con parámetros."
		"funciones_parametrizadas":
			return "Sector 5x4 activo: define una función con parámetros 'def nombre(param):', invócala en tu bucle y transfiere 5 minerales a la nave."
		"comprar_sector_5x5":
			return "Reúne 30 minerales y adquiere SECTOR 5X5 en Mejoras para expandir a cuadrante completo de 5x5 y programar barrido por columnas."
		"barrido_columnas":
			return "Sector 5x5 activo: modulariza tu código y ejecuta un barrido sistemático por columnas subiendo y bajando para entregar 6 minerales a la nave."
		"comprar_protocolo_maestro":
			return "Reúne 35 minerales y adquiere PROTOCOLO MAESTRO en Mejoras para habilitar el sensor de tolva y la misión final."
		"protocolo_maestro":
			return "Despliega el Protocolo Maestro en Sector 5x5 con barrido continuo y entrega 8 minerales a la nave."
		"comprar_sector_6x5":
			return "Reúne 230 Verdes, 100 Morados y 35 Azules en la nave y adquiere SECTOR 6×5 en Terreno."
		"comprar_sector_6x6":
			return "Reúne 320 Verdes, 140 Morados y 55 Azules en la nave y adquiere SECTOR 6×6 en Terreno."
		"cuota_industrial_6x6":
			return "Sector 6×6 activo: usa funciones 'def' y bucles continuos para extraer y entregar 20 minerales en una sola ejecución."
		"comprar_sector_6x7":
			return "Reúne 430 Verdes, 190 Morados y 80 Azules en la nave y adquiere SECTOR 6×7 en Terreno."
		"comprar_sector_7x7":
			return "Reúne 560 Verdes, 250 Morados y 110 Azules en la nave y adquiere SECTOR 7×7 en Terreno."
		"comprar_sector_8x7":
			return "Reúne 700 Verdes, 320 Morados y 145 Azules en la nave y adquiere SECTOR 8×7 en Terreno."
		"comprar_sector_8x8":
			return "Reúne 850 Verdes, 390 Morados y 185 Azules en la nave y adquiere SECTOR 8×8 en Terreno."
		"comprar_reactor_salto":
			return "Reúne 1100 Verdes, 500 Morados y 240 Azules en 8×8 y compra REACTOR DE SALTO en la pestaña Hardware."
		"encendido_reactor":
			return "Prueba final en 8×8: usa 'while', 'def' y 'spid.tiene_espacio()' para entregar 25 minerales y encender la Nave Nodriza."
		"exploracion_3x3":
			return "Terreno 3x3 activo. Combina bucles de recorrido con sensores para localizar, minar y entregar 3 minerales."
		"camino_largo":
			return "Reduce líneas de código: envía la distancia como parámetro a tus órdenes de movimiento (ej. spid.norte(2))."
		"retorno_base":
			return "Navega de retorno usando la condición while not en_base()."
		"variables":
			return "Almacena distancias y valores en variables reutilizables para guiar al Spid por el terreno."
		"comprar_if":
			return "Adquiere el módulo de decisiones condicionales en el Centro de Mejoras."
		"comprar_while":
			return "Adquiere el módulo de automatización condicional en el Centro de Mejoras."
		"ciclo_autonomo":
			return "Mantén una operación autónoma de minado con while hasta completar la carga."
		_:
			return "Completa el objetivo de la misión actual."
	
func _mostrar_mensaje_inicial_ada() -> void:
	if MissionService.objective_completed:
		return
	transmision_ada.mostrar_mensaje(
		"Unidad Spid, enlace establecido. Soy A.D.A., " +
		"la inteligencia de la nave y tu asistente durante la exploración.\n\n" +
		"Antes de comenzar, revisa el Códice de A.D.A. " +
		"Allí encontrarás información sobre las herramientas " +
		"que puedes utilizar durante tus misiones.",
		"progreso",
		10.0
	)


func _mostrar_tutorial(fase: int) -> void:
	if panel_tutorial == null:
		return
	if transmision_ada != null:
		transmision_ada.bloquear_mensajes()
	ada_visible_antes_pestana = transmision_ada != null and transmision_ada.panel != null and transmision_ada.panel.visible
	if transmision_ada != null and ada_visible_antes_pestana:
		transmision_ada.ocultar()
	panel_tutorial.abrir(fase)
	if boton_sistema_ada != null:
		boton_sistema_ada.hide()
	if boton_tienda != null:
		boton_tienda.hide()
	if boton_archivo != null:
		boton_archivo.hide()
	if boton_tutorial != null:
		boton_tutorial.hide()
	if boton_fases != null:
		boton_fases.hide()
	if boton_pausa != null:
		boton_pausa.hide()
	if panel_codigo != null:
		panel_codigo.hide()
	if brujula != null:
		brujula.hide()


func _on_boton_tutorial_pressed() -> void:
	var fase := _obtener_fase_actual()
	_mostrar_tutorial(fase)


func _verificar_y_mostrar_tutorial_fase(fase: int) -> void:
	if panel_tutorial == null:
		return
	if not panel_tutorial.tiene_tutorial(fase):
		return
	if fase in fases_tutorial_mostradas:
		return
	if (panel_tienda != null and panel_tienda.visible) or (panel_archivo != null and panel_archivo.visible):
		fase_tutorial_pendiente = fase
		return
	fases_tutorial_mostradas.append(fase)
	_mostrar_tutorial(fase)


func _on_tutorial_cerrado() -> void:
	if boton_tienda != null:
		boton_tienda.show()
	if boton_sistema_ada != null:
		boton_sistema_ada.show()
	if boton_archivo != null:
		boton_archivo.show()
	if boton_tutorial != null:
		boton_tutorial.show()
	if boton_fases != null:
		boton_fases.show()
	if boton_pausa != null:
		boton_pausa.show()
	if panel_codigo != null:
		panel_codigo.show()
	if brujula != null:
		brujula.show()
	if transmision_ada != null:
		transmision_ada.desbloquear_mensajes()
	if transmision_ada != null and ada_visible_antes_pestana:
		transmision_ada.establecer_panel_abierto(true)
	ada_visible_antes_pestana = false


func _verificar_tutorial_inicio() -> void:
	var fase := _obtener_fase_actual()
	ultima_fase_registrada = fase
	if fase == 0 and MissionService.completed_missions.is_empty():
		_verificar_y_mostrar_tutorial_fase(0)
	elif transmision_ada != null:
		transmision_ada.desbloquear_mensajes()


func _obtener_fase_actual() -> int:
	var m := MissionService.objective_id
	match m:
		"recolectar_primer_mineral":
			return 0
		"ruta_calibracion":
			return 1
		"trabajo_continuo", "cuota_suministro":
			return 2
		"comprar_casillas":
			if "cuota_suministro" in MissionService.completed_missions:
				return 3
			elif "ruta_calibracion" in MissionService.completed_missions:
				return 2
			elif "recolectar_primer_mineral" in MissionService.completed_missions:
				return 1
			return 0
		"senales_inciertas", "comprar_mapa_3x3":
			return 3
		"ciclo_recoleccion", "patrulla_autonoma":
			return 4
		"comprar_sector_3x3", "calibracion_variables", "comprar_telemetria", "telemetria_dinamica":
			return 5
		"comprar_sector_4x3", "patrulla_lista", "barrido_listas_autonomo":
			return 6
		"comprar_sector_4x4", "rutina_funciones", "comprar_sector_5x4", "funciones_parametrizadas":
			return 7
		"comprar_sector_5x5", "barrido_columnas", "comprar_protocolo_maestro", "protocolo_maestro":
			return 8
		"comprar_sector_6x5", "comprar_sector_6x6", "cuota_industrial_6x6":
			return 9
		"comprar_sector_6x7", "comprar_sector_7x7", "comprar_sector_8x7", "comprar_sector_8x8", "comprar_reactor_salto", "encendido_reactor":
			return 10
		_:
			if MissionService.completed_missions.is_empty():
				return 0
			return 0


func _inicializar_menu_pausa() -> void:
	var barra_superior := get_node_or_null("ContenedorTienda")
	if barra_superior != null and boton_pausa == null:
		boton_pausa = Button.new()
		boton_pausa.name = "BotonPausa"
		boton_pausa.text = "PAUSA"
		boton_pausa.tooltip_text = "Abrir menú de pausa y ranuras de guardado (Esc)"
		boton_pausa.focus_mode = Control.FOCUS_NONE
		boton_pausa.add_theme_font_size_override("font_size", 20)
		boton_pausa.add_theme_color_override("font_color", Color("F4F6F2"))
		boton_pausa.add_theme_color_override("font_outline_color", Color("202833"))
		boton_pausa.add_theme_constant_override("outline_size", 3)
		if boton_tutorial != null:
			var normal_st: StyleBox = boton_tutorial.get_theme_stylebox("normal")
			var hover_st: StyleBox = boton_tutorial.get_theme_stylebox("hover")
			if normal_st != null:
				boton_pausa.add_theme_stylebox_override("normal", normal_st)
			if hover_st != null:
				boton_pausa.add_theme_stylebox_override("hover", hover_st)
		else:
			boton_pausa.add_theme_stylebox_override("normal", _estilo_boton_cerrar(Color("37404C"), Color("596372"), 4))
		PrimaryButton.apply(boton_pausa)
		boton_pausa.pressed.connect(_abrir_menu_pausa)
		barra_superior.add_child(boton_pausa)


func _abrir_menu_pausa() -> void:
	var menu_pausa := get_node_or_null("MenuPausa")
	if menu_pausa != null and menu_pausa.has_method("abrir_pausa"):
		menu_pausa.abrir_pausa()


func _inicializar_indicador_guardado() -> void:
	if panel_indicador_guardado != null:
		return
	panel_indicador_guardado = PanelContainer.new()
	panel_indicador_guardado.name = "IndicadorGuardado"
	panel_indicador_guardado.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel_indicador_guardado.z_index = 180
	panel_indicador_guardado.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	panel_indicador_guardado.offset_left = -265.0
	panel_indicador_guardado.offset_top = -54.0
	panel_indicador_guardado.offset_right = -18.0
	panel_indicador_guardado.offset_bottom = -16.0
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.13, 0.16, 0.20, 0.92)
	estilo.border_color = Color("6FAF78")
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(10)
	estilo.content_margin_left = 12
	estilo.content_margin_right = 12
	estilo.content_margin_top = 6
	estilo.content_margin_bottom = 6
	panel_indicador_guardado.add_theme_stylebox_override("panel", estilo)
	panel_indicador_guardado.modulate.a = 0.0
	panel_indicador_guardado.hide()

	label_indicador_guardado = Label.new()
	label_indicador_guardado.text = "✓ Partida guardada"
	label_indicador_guardado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_indicador_guardado.add_theme_font_size_override("font_size", 14)
	label_indicador_guardado.add_theme_color_override("font_color", Color("8BCB91"))
	panel_indicador_guardado.add_child(label_indicador_guardado)
	add_child(panel_indicador_guardado)


func _on_progress_saved_indicador(_progress: Dictionary) -> void:
	if not _interfaz_inicializada:
		return
	var ahora := Time.get_ticks_msec()
	if _ultimo_indicador_guardado_msec > 0 and (ahora - _ultimo_indicador_guardado_msec) < 1500:
		return
	_mostrar_indicador_guardado("✓ Guardado (Ranura %d)" % ProgressService.get_active_slot())


func _mostrar_indicador_guardado(texto: String = "✓ Partida guardada") -> void:
	if panel_indicador_guardado == null or label_indicador_guardado == null:
		return
	_ultimo_indicador_guardado_msec = Time.get_ticks_msec()
	label_indicador_guardado.text = texto
	panel_indicador_guardado.show()
	if _tween_indicador_guardado != null and _tween_indicador_guardado.is_valid():
		_tween_indicador_guardado.kill()
	_tween_indicador_guardado = create_tween()
	_tween_indicador_guardado.tween_property(panel_indicador_guardado, "modulate:a", 1.0, 0.16)
	_tween_indicador_guardado.tween_interval(1.6)
	_tween_indicador_guardado.tween_property(panel_indicador_guardado, "modulate:a", 0.0, 0.30)
	_tween_indicador_guardado.tween_callback(panel_indicador_guardado.hide)


func _guardar_partida_manual(slot_idx: int = -1) -> bool:
	var ok := false
	if slot_idx > 0 and not Supabase.is_authenticated():
		var codigo_actual := caja_codigo.text if caja_codigo != null else ""
		ok = ProgressService.save_local_slot(slot_idx, get_progress_state(), codigo_actual)
	else:
		_solicitar_guardado_codigo()
		ok = ProgressService.save_progress(get_progress_state())
	if ok:
		var msg := "✓ Guardado (Ranura %d)" % ProgressService.get_active_slot() if not Supabase.is_authenticated() else "✓ Partida guardada"
		_mostrar_indicador_guardado(msg)
	return ok


var panel_victoria: Control


func _on_campana_finalizada() -> void:
	_guardar_partida_manual()
	var ocultar_nodos: Array = [
		panel_codigo, panel_mision, panel_tienda, boton_tienda,
		boton_archivo, boton_tutorial, boton_fases, boton_pausa,
		boton_sistema_ada, brujula
	]
	for n in ocultar_nodos:
		if n != null:
			n.hide()
	var mundo := get_parent()
	if mundo != null and mundo.has_method("reproducir_secuencia_despegue"):
		await mundo.reproducir_secuencia_despegue()
	if is_inside_tree():
		_mostrar_panel_victoria()


func _mostrar_panel_victoria() -> void:
	if panel_victoria != null and is_instance_valid(panel_victoria):
		panel_victoria.show()
		return

	var overlay := ColorRect.new()
	overlay.name = "PanelVictoria"
	overlay.color = Color(0.04, 0.06, 0.10, 0.78)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.z_index = 220
	add_child(overlay)
	panel_victoria = overlay

	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(centro)

	var tarjeta := PanelContainer.new()
	tarjeta.custom_minimum_size = Vector2(540, 0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color("202833")
	st.border_color = Color("8BCB91")
	st.set_border_width_all(3)
	st.set_corner_radius_all(20)
	st.shadow_color = Color(0.03, 0.05, 0.08, 0.94)
	st.shadow_size = 12
	st.content_margin_left = 28
	st.content_margin_right = 28
	st.content_margin_top = 26
	st.content_margin_bottom = 26
	tarjeta.add_theme_stylebox_override("panel", st)
	centro.add_child(tarjeta)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	tarjeta.add_child(vbox)

	var titulo := Label.new()
	titulo.text = "¡MISIÓN CUMPLIDA — DESPEGUE EXITOSO!"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titulo.add_theme_font_size_override("font_size", 24)
	titulo.add_theme_color_override("font_color", Color("8BCB91"))
	vbox.add_child(titulo)

	var lineas_codigo := caja_codigo.get_line_count() if caja_codigo != null else 0
	var resumen := Label.new()
	resumen.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	resumen.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	resumen.add_theme_font_size_override("font_size", 16)
	resumen.add_theme_color_override("font_color", Color("F4F6F2"))
	resumen.text = (
		"Has completado la campaña de SpidoCode.\n" +
		"El Reactor de Salto impulsó a la Nave Nodriza y Spid abordó en pleno despegue.\n\n" +
		"Misiones completadas: %d · Script final: %d líneas\n" +
		"Bodega en nave: %dV · %dM · %dA"
	) % [
		MissionService.get_completed_missions().size(),
		lineas_codigo,
		int(nave_colores.get("verde", 0)),
		int(nave_colores.get("morado", 0)),
		int(nave_colores.get("azul", 0))
	]
	vbox.add_child(resumen)

	var btn_libre := Button.new()
	btn_libre.text = "SEGUIR EN MODO LIBRE (8×8)"
	btn_libre.custom_minimum_size = Vector2(0, 48)
	btn_libre.add_theme_font_size_override("font_size", 17)
	btn_libre.add_theme_stylebox_override("normal", _estilo_boton_tienda_item(Color("6FAF78"), Color("8BCB91"), 4))
	btn_libre.add_theme_stylebox_override("hover", _estilo_boton_tienda_item(Color("7CBF85"), Color("8BCB91"), 4))
	PrimaryButton.apply(btn_libre)
	btn_libre.pressed.connect(_on_victoria_modo_libre_pressed)
	vbox.add_child(btn_libre)

	var btn_menu := Button.new()
	btn_menu.text = "VOLVER AL MENÚ PRINCIPAL"
	btn_menu.custom_minimum_size = Vector2(0, 46)
	btn_menu.add_theme_font_size_override("font_size", 16)
	btn_menu.add_theme_stylebox_override("normal", _estilo_boton_tienda_item(Color("3B4350"), Color("596372"), 4))
	btn_menu.add_theme_stylebox_override("hover", _estilo_boton_tienda_item(Color("4D5766"), Color("596372"), 4))
	PrimaryButton.apply(btn_menu)
	btn_menu.pressed.connect(func():
		_guardar_partida_manual()
		get_tree().change_scene_to_file("res://escenas/menu_inicio.tscn")
	)
	vbox.add_child(btn_menu)


func _on_victoria_modo_libre_pressed() -> void:
	if panel_victoria != null and is_instance_valid(panel_victoria):
		panel_victoria.queue_free()
		panel_victoria = null
	var mundo := get_parent()
	if mundo != null and mundo.has_method("restaurar_escena_tras_despegue"):
		mundo.restaurar_escena_tras_despegue()
	for n in [panel_codigo, panel_mision, boton_tienda, boton_archivo, boton_tutorial, boton_fases, boton_pausa, boton_sistema_ada, brujula]:
		if n != null:
			n.show()
