extends Control

signal cerrado

# Códice
const CONOCIMIENTOS := {
	"objeto": {
		"nombre": "Objeto",
		"categoria": "Fundamentos",
		"descripcion": "En programación orientada a objetos (POO), un objeto es una entidad que combina propiedades y acciones. En SpidoCode, tu Spid es el objeto principal que controlas mediante código.",
		"sintaxis": "spid.<metodo>()",
		"ejemplo": "spid.minar()\n# 'spid' es el objeto que ejecuta la instrucción.",
		"errores": "Escribir mal el nombre del objeto o usar mayúsculas (ej: Spid.minar() o rver.minar())."
	},
	"metodo": {
		"nombre": "Método",
		"categoria": "Fundamentos",
		"descripcion": "Un método es una acción o comando que un objeto sabe realizar. Siempre va acompañado de paréntesis '()', que pueden o no llevar datos en su interior.",
		"sintaxis": "objeto.nombre_metodo()",
		"ejemplo": "spid.minar()\nspid.transferir()\nspid.norte()",
		"errores": "Olvidar los paréntesis obligatorios (ej: escribir 'spid.minar' sin '()') o usar comas en vez de puntos."
	},
	"secuencia": {
		"nombre": "Secuencia de Código",
		"categoria": "Fundamentos",
		"descripcion": "El ordenador ejecuta las instrucciones en orden secuencial: de arriba hacia abajo y una por una. El orden lógico de tus líneas determina si el spid cumple o falla la misión.",
		"sintaxis": "instruccion_1\ninstruccion_2\ninstruccion_3",
		"ejemplo": "spid.norte()\nspid.minar()\nspid.sur()\nspid.transferir()",
		"errores": "Intentar transferir antes de minar o antes de regresar a la casilla de la nave."
	},
	"parametro": {
		"nombre": "Parámetros (Argumentos)",
		"categoria": "Fundamentos",
		"descripcion": "Los parámetros son valores numéricos que enviamos dentro de los paréntesis de un método para modificar su comportamiento, como indicar la cantidad exacta de pasos a avanzar.",
		"sintaxis": "spid.direccion(cantidad)",
		"ejemplo": "spid.norte(2)  # Avanza dos casillas al norte\nspid.sur(3)    # Avanza tres casillas al sur",
		"errores": "Enviar números negativos, texto o enviar parámetros a comandos que no los reciben (como spid.minar(5))."
	},
	"bucle_while": {
		"nombre": "Bucle While (Automatización)",
		"categoria": "Control",
		"descripcion": "Estructura de control que repite un bloque de instrucciones continuamente mientras una condición sea verdadera. Permite automatizar rutinas continuas de suministro y patrullaje.",
		"sintaxis": "while <condicion>:\n    <instrucciones_con_sangria>",
		"ejemplo": "# Ciclo continuo de suministro:\nwhile True:\n    spid.norte()\n    spid.minar()\n    spid.sur()\n    spid.transferir()\n\n# O condición de minerales en nave:\nwhile spid.minerales_en_nave() < 20:\n    spid.norte()\n    spid.minar()\n    spid.sur()\n    spid.transferir()",
		"errores": "Olvidar los dos puntos ':' al final, olvidar aplicar sangría a las acciones interiores, o no incluir una condición de parada o retorno a base."
	},
	"bucle_for": {
		"nombre": "Bucle For (Repetición y Control)",
		"categoria": "Control",
		"descripcion": "Repite un bloque usando range(N), range(inicio, fin, paso) o recorriendo una lista. Dentro de 'for' y 'while' puedes usar 'break' para salir del bucle y 'continue' para saltar a la siguiente iteración.",
		"sintaxis": "for i in range(N):\nfor i in range(inicio, fin):\nfor dir in lista:\n    break / continue",
		"ejemplo": "for paso in range(1, 6):\n    if paso % 2 == 0:\n        continue\n    spid.norte()\n    if spid.hay_mineral():\n        spid.minar()\n        break",
		"errores": "Olvidar los dos puntos ':' al final, usar range(0), o usar 'break'/'continue' fuera de un bucle."
	},
	"condicional_if": {
		"nombre": "Condicionales (If / Elif / Lógica)",
		"categoria": "Control",
		"descripcion": "Toma decisiones con 'if', 'elif' y 'else'. Puedes combinar varias condiciones usando 'and' (&), 'or' (|) y 'not', además de comparar valores con ==, !=, <, <=, > y >=.",
		"sintaxis": "if <cond1> and <cond2>:\n    ...\nelif <cond3> or not <cond4>:\n    ...\nelse:\n    ...",
		"ejemplo": "if spid.hay_mineral() and spid.valor_mineral() >= 3:\n    spid.minar()\nelif spid.hay_mineral() or not spid.en_base():\n    spid.norte()\nelse:\n    spid.transferir()",
		"errores": "Usar '=' en vez de '==' al comparar, olvidar ':' al final o olvidar '()' en los sensores."
	},
	"variable": {
		"nombre": "Variables y Operadores",
		"categoria": "Organización",
		"descripcion": "Almacena números, textos o resultados en memoria. Soporta operaciones con precedencia real (*, //, %, +, -), paréntesis y asignaciones compuestas (+=, -=, *=, //=, %=).",
		"sintaxis": "x = (2 + 3) * 2\nx += 1\nx -= 1",
		"ejemplo": "pasos = 1\npasos += 1\nspid.norte(pasos)\nspid.minar()\nspid.sur(pasos)\nspid.transferir()",
		"errores": "Usar una variable antes de definirla o dividir por cero con '// 0'."
	},
	"lista": {
		"nombre": "Listas y Colecciones",
		"categoria": "Organización",
		"descripcion": "Guarda secuencias de direcciones o valores en una lista [...]. Puedes consultar su tamaño con len(lista), agregar con .append(x), quitar con .pop() y leer o modificar por índice (incluso negativo como lista[-1]).",
		"sintaxis": "ruta = [\"norte\", \"este\"]\nruta.append(\"sur\")\ntotal = len(ruta)\nprimera = ruta[0]",
		"ejemplo": "ruta = [\"norte\", \"este\"]\nruta.append(\"sur\")\nfor i in range(0, len(ruta)):\n    spid.mover(ruta[i])",
		"errores": "Acceder a un índice fuera de rango o hacer pop() en una lista vacía."
	},
	"funcion": {
		"nombre": "Funciones Propias (def / return)",
		"categoria": "Organización",
		"descripcion": "Define bloques reutilizables con 'def nombre():' o con parámetros 'def nombre(pasos):'. Usa 'return' para salir temprano o devolver un resultado.",
		"sintaxis": "def rutina(pasos):\n    if pasos <= 0:\n        return\n    spid.norte(pasos)",
		"ejemplo": "def recolectar(pasos):\n    if pasos <= 0:\n        return\n    spid.norte(pasos)\n    if spid.hay_mineral():\n        spid.minar()\n    spid.sur(pasos)\n\nrecolectar(2)",
		"errores": "Llamar a la función antes de definirla, pasar un número incorrecto de argumentos o usar 'return' fuera de 'def'."
	},
	"movimiento": {
		"nombre": "Movimiento y spid.mover()",
		"categoria": "Comandos",
		"descripcion": "Ordena al Spid desplazarse por la cuadrícula del mapa. También puedes usar spid.mover(direccion, pasos) con textos o elementos de una lista.",
		"sintaxis": "spid.norte(pasos)\nspid.sur(pasos)\nspid.este(pasos)\nspid.oeste(pasos)\nspid.mover(dir, pasos)",
		"ejemplo": "spid.norte()   # Avanza 1 casilla\nspid.sur(2)    # Avanza 2 casillas\nspid.mover(\"este\", 2)",
		"errores": "Chocar con los límites del mapa o ingresar parámetros no numéricos."
	},
	"acciones": {
		"nombre": "Minería y Transferencia",
		"categoria": "Comandos",
		"descripcion": "Extrae cristales verdes, morados y azules (1 unidad por veta) y transfiérelos en la base a sus tanques independientes para financiar mejoras de Terreno, Hardware y Código. Morados requieren Potencia de Taladro Nv. 1 y Azules Nv. 2.",
		"sintaxis": "spid.minar()\nspid.transferir()\nspid.puede_minar()",
		"ejemplo": "if spid.hay_mineral() and spid.puede_minar():\n    spid.minar()\nif spid.en_base() and spid.minerales_en_spid() > 0:\n    spid.transferir()",
		"errores": "Intentar minar sin energía/taladro suficiente o con tolva llena; intentar transferir fuera de la base (0, 0)."
	},
	"sensores": {
		"nombre": "Sensores del Spid",
		"categoria": "Comandos",
		"descripcion": "Sensores integrados para evaluar el entorno, carga, valor/color del mineral y coordenadas en tiempo real.",
		"sintaxis": "spid.hay_mineral()\nspid.valor_mineral()\nspid.tipo_mineral()\nspid.tiene_espacio()\nspid.en_base()\nspid.verdes_en_nave()\nspid.morados_en_nave()\nspid.azules_en_nave()\nspid.pos_x()\nspid.pos_y()\nspid.tamano_mundo()",
		"ejemplo": "# Priorizar el color que más falte en la nave:\nif spid.tipo_mineral() == \"azul\" or spid.morados_en_nave() < 20:\n    spid.minar()\nwhile spid.pos_x() > 0:\n    spid.oeste()\nwhile spid.pos_y() > 0:\n    spid.sur()",
		"errores": "Olvidar los paréntesis '()' al llamar al sensor, o usar '=' en lugar de '==' al comparar."
	},
	"telemetria": {
		"nombre": "Telemetría y Control de Bucles",
		"categoria": "Control",
		"descripcion": "Consulta el tamaño del sector con spid.tamano_mundo() y controla el flujo de tus bucles con 'break' (salir del bucle) y 'continue' (saltar a la siguiente vuelta).",
		"sintaxis": "limite = spid.tamano_mundo()\nfor i in range(limite):\n    if not spid.tiene_espacio():\n        break",
		"ejemplo": "for paso in range(spid.tamano_mundo() * 2):\n    if spid.hay_mineral():\n        spid.minar()\n    if not spid.tiene_espacio():\n        break\n    spid.norte()",
		"errores": "Usar 'break' o 'continue' fuera de un bucle for o while."
	},
	"protocolo_maestro": {
		"nombre": "Protocolo Maestro (Tolva Autónoma)",
		"categoria": "Control",
		"descripcion": "Usa spid.tiene_espacio() para patrullar el mapa continuamente y regresar a la base solo cuando la tolva esté llena.",
		"sintaxis": "while spid.tiene_espacio():\n    ...",
		"ejemplo": "while True:\n    while spid.tiene_espacio() and spid.pos_y() < spid.tamano_mundo():\n        if spid.hay_mineral():\n            spid.minar()\n        spid.norte()\n    while spid.pos_y() > 0:\n        spid.sur()\n    spid.transferir()",
		"errores": "Olvidar regresar a la base (0, 0) antes de llamar a spid.transferir()."
	},
	"sensores_color": {
		"nombre": "Sensores de Color y Bodega",
		"categoria": "Control",
		"descripcion": "Consulta el tipo de veta bajo Spid y el saldo individual de cada tanque en la nave para priorizar el color que más necesitas.",
		"sintaxis": "spid.tipo_mineral()\nspid.puede_minar()\nspid.verdes_en_nave()\nspid.morados_en_nave()\nspid.azules_en_nave()",
		"ejemplo": "if spid.hay_mineral() and spid.puede_minar():\n    if spid.tipo_mineral() == \"verde\" or spid.morados_en_nave() < 80:\n        spid.minar()",
		"errores": "Saltar todas las vetas de un color sin reciclarlas o olvidar comparar textos entre comillas (== \"verde\")."
	},
	"navegacion_gps": {
		"nombre": "Navegación por Coordenadas GPS",
		"categoria": "Control",
		"descripcion": "Lee la posición exacta de Spid relativa a la base (0, 0) para programar rutas adaptativas y retorno directo desde cualquier casilla.",
		"sintaxis": "spid.pos_x()\nspid.pos_y()\nspid.en_base()",
		"ejemplo": "while spid.pos_x() > 0:\n    spid.oeste()\nwhile spid.pos_x() < 0:\n    spid.este()\nwhile spid.pos_y() > 0:\n    spid.sur()\nwhile spid.pos_y() < 0:\n    spid.norte()",
		"errores": "Confundir el signo de pos_y() (positivo hacia el norte, negativo hacia el sur) o no volver a (0, 0) antes de transferir."
	}
}

const SIMBOLOS := [
	{ "label": "=",    "valor": "=",    "tooltip": "Igual / Asignación" },
	{ "label": "==",   "valor": "==",   "tooltip": "Igual a (comparación)" },
	{ "label": "!=",   "valor": "!=",   "tooltip": "Diferente de" },
	{ "label": "<",    "valor": "<",    "tooltip": "Menor que" },
	{ "label": ">",    "valor": ">",    "tooltip": "Mayor que" },
	{ "label": "<=",   "valor": "<=",   "tooltip": "Menor o igual que" },
	{ "label": ">=",   "valor": ">=",   "tooltip": "Mayor o igual que" },
	{ "label": ":",    "valor": ":",    "tooltip": "Dos puntos (bloque de código)" },
	{ "label": "( )",  "valor": "()",   "tooltip": "Paréntesis" },
	{ "label": "[ ]",  "valor": "[]",   "tooltip": "Corchetes (listas)" },
	{ "label": "#",    "valor": "# ",   "tooltip": "Comentario" },
	{ "label": "   ",  "valor": "    ", "tooltip": "4 espacios (sangría)" },
	{ "label": "True", "valor": "True", "tooltip": "Verdadero (booleano)" },
	{ "label": "False","valor": "False","tooltip": "Falso (booleano)" },
]

var categoria_actual: String = "Comandos"
var concepto_actual_id: String = "movimiento"

@onready var cuerpo_conceptos: HBoxContainer = $Centro/PanelPrincipal/VBox/Cuerpo
@onready var cuerpo_teclado: PanelContainer = $Centro/PanelPrincipal/VBox/CuerpoTeclado

@onready var contenedor_lista: VBoxContainer = $Centro/PanelPrincipal/VBox/Cuerpo/ColumnaIzquierda/Scroll/ListaConceptos
@onready var label_titulo: Label = $Centro/PanelPrincipal/VBox/Cuerpo/ColumnaDerecha/Scroll/Detalle/TituloConcepto
@onready var label_estado: Label = $Centro/PanelPrincipal/VBox/Cuerpo/ColumnaDerecha/Scroll/Detalle/EstadoConcepto
@onready var txt_descripcion: RichTextLabel = $Centro/PanelPrincipal/VBox/Cuerpo/ColumnaDerecha/Scroll/Detalle/Descripcion
@onready var txt_sintaxis: RichTextLabel = $Centro/PanelPrincipal/VBox/Cuerpo/ColumnaDerecha/Scroll/Detalle/Sintaxis
@onready var txt_ejemplo: RichTextLabel = $Centro/PanelPrincipal/VBox/Cuerpo/ColumnaDerecha/Scroll/Detalle/Ejemplo
@onready var txt_errores: RichTextLabel = $Centro/PanelPrincipal/VBox/Cuerpo/ColumnaDerecha/Scroll/Detalle/Errores

@onready var btn_fundamentos: Button = $Centro/PanelPrincipal/VBox/Pestanas/BotonFundamentos
@onready var btn_control: Button = $Centro/PanelPrincipal/VBox/Pestanas/BotonControl
@onready var btn_organizacion: Button = $Centro/PanelPrincipal/VBox/Pestanas/BotonOrganizacion
@onready var btn_comandos: Button = $Centro/PanelPrincipal/VBox/Pestanas/BotonComandos
@onready var btn_teclado: Button = $Centro/PanelPrincipal/VBox/Pestanas/BotonTeclado

@onready var grid_simbolos: HFlowContainer = $Centro/PanelPrincipal/VBox/CuerpoTeclado/Scroll/VBoxSym/GridSimbolos
@onready var label_feedback: Label = $Centro/PanelPrincipal/VBox/CuerpoTeclado/Scroll/VBoxSym/FeedbackSimbolos

var estilo_concepto_normal: StyleBoxFlat
var estilo_concepto_hover: StyleBoxFlat
var estilo_concepto_selected: StyleBoxFlat
var estilo_concepto_cifrado: StyleBoxFlat
var botones_por_id: Dictionary = {}
var _tween_feedback: Tween
var _boton_copiar_ejemplo: Button
var _ejemplo_actual: String = ""


func _ready() -> void:
	hide()
	_inicializar_estilos_conceptos()
	_habilitar_seleccion_texto()
	btn_fundamentos.pressed.connect(_cambiar_categoria.bind("Fundamentos"))
	btn_control.pressed.connect(_cambiar_categoria.bind("Control"))
	btn_organizacion.pressed.connect(_cambiar_categoria.bind("Organización"))
	btn_comandos.pressed.connect(_cambiar_categoria.bind("Comandos"))
	if btn_teclado != null:
		btn_teclado.pressed.connect(_cambiar_categoria.bind("Teclado"))
	$Centro/PanelPrincipal/VBox/Cabecera/BotonCerrar.pressed.connect(cerrar)
	_construir_teclado()
	_crear_boton_copiar_ejemplo()


func _crear_boton_copiar_ejemplo() -> void:
	var detalle := get_node_or_null("Centro/PanelPrincipal/VBox/Cuerpo/ColumnaDerecha/Scroll/Detalle")
	if detalle == null or txt_ejemplo == null:
		return
	_boton_copiar_ejemplo = Button.new()
	_boton_copiar_ejemplo.text = "COPIAR EJEMPLO"
	_boton_copiar_ejemplo.custom_minimum_size = Vector2(180, 36)
	_boton_copiar_ejemplo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_boton_copiar_ejemplo.add_theme_font_size_override("font_size", 13)
	_boton_copiar_ejemplo.add_theme_color_override("font_color", Color("F4F6F2"))
	_boton_copiar_ejemplo.add_theme_stylebox_override("normal", _crear_estilo_teclado(Color("4A7B56"), Color("6FAF78")))
	_boton_copiar_ejemplo.add_theme_stylebox_override("hover", _crear_estilo_teclado(Color("6FAF78"), Color("8BCB91")))
	_boton_copiar_ejemplo.pressed.connect(func():
		if not _ejemplo_actual.is_empty():
			DisplayServer.clipboard_set(_ejemplo_actual)
			_boton_copiar_ejemplo.text = "¡COPIADO AL PORTAPAPELES!"
			get_tree().create_timer(1.5).timeout.connect(func():
				if is_instance_valid(_boton_copiar_ejemplo):
					_boton_copiar_ejemplo.text = "COPIAR EJEMPLO"
			)
	)
	detalle.add_child(_boton_copiar_ejemplo)
	detalle.move_child(_boton_copiar_ejemplo, txt_ejemplo.get_index() + 1)


func _habilitar_seleccion_texto() -> void:
	for txt in [txt_ejemplo, txt_sintaxis, txt_descripcion, txt_errores]:
		if txt != null:
			txt.selection_enabled = true
			txt.context_menu_enabled = true
			txt.focus_mode = Control.FOCUS_CLICK



func _inicializar_estilos_conceptos() -> void:
	estilo_concepto_normal = StyleBoxFlat.new()
	estilo_concepto_normal.bg_color = Color("596372")
	estilo_concepto_normal.border_color = Color("454D5A")
	estilo_concepto_normal.set_border_width_all(3)
	estilo_concepto_normal.border_width_bottom = 5
	estilo_concepto_normal.set_corner_radius_all(12)
	estilo_concepto_normal.content_margin_left = 14.0
	estilo_concepto_normal.content_margin_top = 8.0
	estilo_concepto_normal.content_margin_right = 14.0
	estilo_concepto_normal.content_margin_bottom = 8.0
	estilo_concepto_normal.shadow_color = Color("202833")
	estilo_concepto_normal.shadow_offset = Vector2(0, 5)

	estilo_concepto_hover = StyleBoxFlat.new()
	estilo_concepto_hover.bg_color = Color("8BCB91")
	estilo_concepto_hover.border_color = Color("6FAF78")
	estilo_concepto_hover.set_border_width_all(3)
	estilo_concepto_hover.border_width_bottom = 6
	estilo_concepto_hover.set_corner_radius_all(12)
	estilo_concepto_hover.content_margin_left = 14.0
	estilo_concepto_hover.content_margin_top = 8.0
	estilo_concepto_hover.content_margin_right = 14.0
	estilo_concepto_hover.content_margin_bottom = 8.0
	estilo_concepto_hover.expand_margin_left = 1.0
	estilo_concepto_hover.expand_margin_top = 1.0
	estilo_concepto_hover.expand_margin_right = 1.0
	estilo_concepto_hover.expand_margin_bottom = 1.0
	estilo_concepto_hover.shadow_color = Color("202833")
	estilo_concepto_hover.shadow_offset = Vector2(0, 6)

	estilo_concepto_selected = StyleBoxFlat.new()
	estilo_concepto_selected.bg_color = Color("9ED9A3")
	estilo_concepto_selected.border_color = Color("6FAF78")
	estilo_concepto_selected.set_border_width_all(3)
	estilo_concepto_selected.border_width_bottom = 6
	estilo_concepto_selected.set_corner_radius_all(12)
	estilo_concepto_selected.content_margin_left = 14.0
	estilo_concepto_selected.content_margin_top = 8.0
	estilo_concepto_selected.content_margin_right = 14.0
	estilo_concepto_selected.content_margin_bottom = 8.0
	estilo_concepto_selected.shadow_color = Color("202833")
	estilo_concepto_selected.shadow_offset = Vector2(0, 6)

	estilo_concepto_cifrado = StyleBoxFlat.new()
	estilo_concepto_cifrado.bg_color = Color(0.27, 0.3, 0.35, 0.7)
	estilo_concepto_cifrado.border_color = Color(0.35, 0.39, 0.45, 0.75)
	estilo_concepto_cifrado.set_border_width_all(2)
	estilo_concepto_cifrado.set_corner_radius_all(12)
	estilo_concepto_cifrado.content_margin_left = 14.0
	estilo_concepto_cifrado.content_margin_top = 8.0
	estilo_concepto_cifrado.content_margin_right = 14.0
	estilo_concepto_cifrado.content_margin_bottom = 8.0


func abrir() -> void:
	show()
	_cambiar_categoria("Fundamentos")


func abrir_concepto(id_clave: String) -> void:
	show()
	if CONOCIMIENTOS.has(id_clave):
		var cat: String = str(CONOCIMIENTOS[id_clave].get("categoria", "Fundamentos"))
		_cambiar_categoria(cat)
		_seleccionar_concepto(id_clave)
	else:
		_cambiar_categoria("Fundamentos")


func cerrar() -> void:
	hide()
	cerrado.emit()


func _cambiar_categoria(categoria: String) -> void:
	categoria_actual = categoria

	# Resaltar pestaña activa
	btn_fundamentos.modulate = Color(1.2, 1.2, 1.2) if categoria == "Fundamentos" else Color(0.7, 0.7, 0.7)
	btn_control.modulate = Color(1.2, 1.2, 1.2) if categoria == "Control" else Color(0.7, 0.7, 0.7)
	btn_organizacion.modulate = Color(1.2, 1.2, 1.2) if categoria == "Organización" else Color(0.7, 0.7, 0.7)
	btn_comandos.modulate = Color(1.2, 1.2, 1.2) if categoria == "Comandos" else Color(0.7, 0.7, 0.7)
	if btn_teclado != null:
		btn_teclado.modulate = Color(1.2, 1.2, 1.2) if categoria == "Teclado" else Color(0.7, 0.7, 0.7)

	if categoria == "Teclado":
		if cuerpo_conceptos != null:
			cuerpo_conceptos.hide()
		if cuerpo_teclado != null:
			cuerpo_teclado.show()
	else:
		if cuerpo_teclado != null:
			cuerpo_teclado.hide()
		if cuerpo_conceptos != null:
			cuerpo_conceptos.show()
		_poblar_lista_conceptos()


func _poblar_lista_conceptos() -> void:
	botones_por_id.clear()
	for hijo in contenedor_lista.get_children():
		hijo.queue_free()

	var conocimientos_desbloqueados: Array = MissionService.get_unlocked_knowledge()
	var primer_concepto := ""

	for id_clave in CONOCIMIENTOS:
		var datos = CONOCIMIENTOS[id_clave]
		if datos["categoria"] != categoria_actual:
			continue

		var esta_desbloqueado = id_clave in conocimientos_desbloqueados or datos["categoria"] == "Comandos"
		var boton := Button.new()
		boton.text = datos["nombre"] if esta_desbloqueado else "CIFRADO: " + datos["nombre"]
		boton.alignment = HORIZONTAL_ALIGNMENT_LEFT
		boton.custom_minimum_size = Vector2(0, 42)
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		boton.add_theme_font_size_override("font_size", 14)
		boton.add_theme_color_override("font_outline_color", Color("202833"))
		boton.add_theme_constant_override("outline_size", 2)

		if esta_desbloqueado:
			boton.add_theme_color_override("font_color", Color("F4F6F2"))
			boton.add_theme_color_override("font_hover_color", Color.WHITE)
			boton.add_theme_stylebox_override("normal", estilo_concepto_normal)
			boton.add_theme_stylebox_override("hover", estilo_concepto_hover)
			boton.add_theme_stylebox_override("focus", estilo_concepto_selected)
		else:
			boton.add_theme_color_override("font_color", Color(0.45, 0.6, 0.5, 0.75))
			boton.add_theme_color_override("font_hover_color", Color(0.6, 0.75, 0.65, 0.9))
			boton.add_theme_stylebox_override("normal", estilo_concepto_cifrado)
			boton.add_theme_stylebox_override("hover", estilo_concepto_hover)
			boton.add_theme_stylebox_override("focus", estilo_concepto_cifrado)

		botones_por_id[id_clave] = boton
		boton.pressed.connect(_seleccionar_concepto.bind(id_clave))
		contenedor_lista.add_child(boton)

		if primer_concepto.is_empty():
			primer_concepto = id_clave

	if not primer_concepto.is_empty():
		_seleccionar_concepto(primer_concepto)


func _seleccionar_concepto(id_clave: String) -> void:
	concepto_actual_id = id_clave
	var datos = CONOCIMIENTOS.get(id_clave, {})
	var esta_desbloqueado = id_clave in MissionService.get_unlocked_knowledge() or datos.get("categoria", "") == "Comandos"

	# Resaltar el botón activo en la lista
	for clave in botones_por_id:
		var btn: Button = botones_por_id[clave]
		if is_instance_valid(btn):
			var desbloq = clave in MissionService.get_unlocked_knowledge() or CONOCIMIENTOS.get(clave, {}).get("categoria", "") == "Comandos"
			if clave == id_clave:
				btn.add_theme_stylebox_override("normal", estilo_concepto_selected)
			else:
				btn.add_theme_stylebox_override("normal", estilo_concepto_normal if desbloq else estilo_concepto_cifrado)

	if esta_desbloqueado:
		label_titulo.text = datos.get("nombre", "").to_upper()
		label_estado.text = "ESTADO: DESBLOQUEADO"
		label_estado.modulate = Color(0.7608024, 0.9369633, 0.7753063)
		txt_descripcion.text = datos.get("descripcion", "")
		txt_sintaxis.text = "[code]" + datos.get("sintaxis", "") + "[/code]"
		_ejemplo_actual = str(datos.get("ejemplo", ""))
		txt_ejemplo.text = "[code]" + _ejemplo_actual + "[/code]"
		txt_errores.text = datos.get("errores", "")
		if _boton_copiar_ejemplo != null:
			_boton_copiar_ejemplo.visible = not _ejemplo_actual.is_empty()
			_boton_copiar_ejemplo.text = "COPIAR EJEMPLO"
	else:
		_ejemplo_actual = ""
		if _boton_copiar_ejemplo != null:
			_boton_copiar_ejemplo.visible = false
		label_titulo.text = datos.get("nombre", "").to_upper() + " - ENCRIPTADO"
		label_estado.text = "ESTADO: ARCHIVO CIFRADO"
		label_estado.modulate = Color(0.9, 0.4, 0.4)
		txt_descripcion.text = "Este banco de datos se encuentra cifrado. Para descifrarlo debes desbloquear y superar misiones de exploración avanzadas en el asteroide."
		txt_sintaxis.text = "[code]??? [/code]"
		txt_ejemplo.text = "[code]# ACCESO DENEGADO POR SEGURIDAD DE A.D.A.[/code]"
		txt_errores.text = "Información clasificada hasta nueva asignación de misión."


func _construir_teclado() -> void:
	if grid_simbolos != null and grid_simbolos.get_child_count() == 0:
		for sym in SIMBOLOS:
			var btn := Button.new()
			btn.text = sym["label"]
			btn.tooltip_text = sym["tooltip"]
			btn.custom_minimum_size = Vector2(80, 50)
			btn.add_theme_font_size_override("font_size", 18)
			btn.add_theme_color_override("font_color", Color("F4F6F2"))
			var estilo := _crear_estilo_teclado(Color("3D4756"), Color("545F72"))
			var estilo_hover := _crear_estilo_teclado(Color("6FAF78"), Color("4F8F5B"))
			btn.add_theme_stylebox_override("normal", estilo)
			btn.add_theme_stylebox_override("hover", estilo_hover)
			btn.add_theme_stylebox_override("focus", estilo)
			btn.pressed.connect(_copiar_al_portapapeles.bind(sym["valor"], sym["label"]))
			grid_simbolos.add_child(btn)


func _crear_estilo_teclado(fondo: Color, borde: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fondo
	s.border_color = borde
	s.set_border_width_all(2)
	s.border_width_bottom = 3
	s.set_corner_radius_all(8)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	s.shadow_color = Color("111720")
	s.shadow_offset = Vector2(0, 2)
	return s


func _copiar_al_portapapeles(valor: String, nombre: String) -> void:
	DisplayServer.clipboard_set(valor)
	_mostrar_feedback_teclado("¡Copiado al portapapeles: " + nombre + "!")


func _mostrar_feedback_teclado(msg: String) -> void:
	if label_feedback == null:
		return
	label_feedback.text = msg
	label_feedback.modulate.a = 1.0
	if _tween_feedback != null and _tween_feedback.is_valid():
		_tween_feedback.kill()
	_tween_feedback = create_tween()
	_tween_feedback.tween_interval(1.8)
	_tween_feedback.tween_property(label_feedback, "modulate:a", 0.0, 0.4)
