extends RefCounted
## Diseño de Tienda estilo CodeMarket en 3 pestañas: Terreno, Hardware y Código.

const BG := Color("202833")
const CANVAS_BG := Color("2C3440")
const CARD_LOCKED := Color("202833")
const CARD_READY := Color("4D5766")
const CARD_READY_WAIT := Color("3B4350")
const CARD_BOUGHT := Color("2B4B35")
const DETAIL_BG := Color("28303B")
const GREEN := Color("6FAF78")
const GREEN_BRIGHT := Color("8BCB91")
const GREEN_DARK := Color("4A7B56")
const GRAY_LIGHT := Color("8E97A4")
const GRAY_BORDER := Color("596372")
const GRAY_DARK_BORDER := Color("3B4350")
const TAB_INACTIVE := Color("37404C")
const TEXT := Color("F4F6F2")
const TEXT_MUTED := Color("9AA3AF")
const SHADOW := Color("111720")

const TABS := ["Terreno", "Hardware", "Código"]

# Definición visual de nodos por pestaña (posiciones en lienzo de ~870x305)
const ARBOL_TABS := {
	"Terreno": [
		{"id": "BASE_1X1", "nombre": "Base 1×1", "pos": Vector2(20, 16), "hijos": ["EXPANSION_1"]},
		{"id": "EXPANSION_1", "nombre": "Corredor 1×3", "pos": Vector2(190, 16), "hijos": ["EXPANSION_2"]},
		{"id": "EXPANSION_2", "nombre": "Sector 2×3", "pos": Vector2(360, 16), "hijos": ["EXPANSION_3"]},
		{"id": "EXPANSION_3", "nombre": "Sector 3×3", "pos": Vector2(530, 16), "hijos": ["SECTOR_4X3"]},
		{"id": "SECTOR_4X3", "nombre": "Sector 4×3", "pos": Vector2(700, 16), "hijos": ["SECTOR_4X4"]},
		{"id": "SECTOR_4X4", "nombre": "Sector 4×4", "pos": Vector2(700, 114), "hijos": ["SECTOR_5X4"]},
		{"id": "SECTOR_5X4", "nombre": "Sector 5×4", "pos": Vector2(530, 114), "hijos": ["SECTOR_5X5"]},
		{"id": "SECTOR_5X5", "nombre": "Sector 5×5", "pos": Vector2(360, 114), "hijos": ["SECTOR_6X5"]},
		{"id": "SECTOR_6X5", "nombre": "Sector 6×5", "pos": Vector2(190, 114), "hijos": ["SECTOR_6X6"]},
		{"id": "SECTOR_6X6", "nombre": "Sector 6×6", "pos": Vector2(20, 114), "hijos": ["SECTOR_6X7"]},
		{"id": "SECTOR_6X7", "nombre": "Sector 6×7", "pos": Vector2(20, 212), "hijos": ["SECTOR_7X7"]},
		{"id": "SECTOR_7X7", "nombre": "Sector 7×7", "pos": Vector2(245, 212), "hijos": ["SECTOR_8X7"]},
		{"id": "SECTOR_8X7", "nombre": "Sector 8×7", "pos": Vector2(470, 212), "hijos": ["SECTOR_8X8"]},
		{"id": "SECTOR_8X8", "nombre": "Sector 8×8", "pos": Vector2(695, 212), "hijos": []},
	],
	"Hardware": [
		{"id": "MINERIA_RAPIDA", "nombre": "Vel. Taladro", "pos": Vector2(20, 55), "hijos": ["HW_DRILL_TIER", "HW_SHIP_CAP"]},
		{"id": "HW_DRILL_TIER", "nombre": "Pot. Taladro", "pos": Vector2(230, 55), "hijos": ["HW_MOVE_SPEED"]},
		{"id": "HW_MOVE_SPEED", "nombre": "Motores", "pos": Vector2(440, 55), "hijos": ["HW_SPID_CAP"]},
		{"id": "HW_SPID_CAP", "nombre": "Tolva Spid", "pos": Vector2(650, 55), "hijos": []},
		{"id": "HW_SHIP_CAP", "nombre": "Bodega Nave", "pos": Vector2(20, 185), "hijos": ["HW_REFINERY"]},
		{"id": "HW_REFINERY", "nombre": "Refinador", "pos": Vector2(195, 185), "hijos": ["TELEMETRIA"]},
		{"id": "TELEMETRIA", "nombre": "Telemetría", "pos": Vector2(370, 185), "hijos": ["PROTOCOLO_MAESTRO"]},
		{"id": "PROTOCOLO_MAESTRO", "nombre": "Protocolo Maestro", "pos": Vector2(545, 185), "hijos": ["REACTOR_SALTO"]},
		{"id": "REACTOR_SALTO", "nombre": "Reactor Salto", "pos": Vector2(720, 185), "hijos": []},
	],
	"Código": [
		{"id": "BUCLE_WHILE", "nombre": "while", "pos": Vector2(20, 16), "hijos": ["CONDICIONAL_IF"]},
		{"id": "CONDICIONAL_IF", "nombre": "if / elif / and / or", "pos": Vector2(245, 16), "hijos": ["BUCLE_FOR"]},
		{"id": "BUCLE_FOR", "nombre": "for / range()", "pos": Vector2(470, 16), "hijos": ["VARIABLES"]},
		{"id": "VARIABLES", "nombre": "Variables (+=)", "pos": Vector2(695, 16), "hijos": ["TELEMETRIA"]},
		{"id": "TELEMETRIA", "nombre": "break / continue", "pos": Vector2(695, 114), "hijos": ["SECTOR_4X3"]},
		{"id": "SECTOR_4X3", "nombre": "Listas / len()", "pos": Vector2(470, 114), "hijos": ["SECTOR_4X4"]},
		{"id": "SECTOR_4X4", "nombre": "def / return", "pos": Vector2(245, 114), "hijos": ["SECTOR_5X4"]},
		{"id": "SECTOR_5X4", "nombre": "def(params)", "pos": Vector2(20, 114), "hijos": ["PROTOCOLO_MAESTRO"]},
		{"id": "PROTOCOLO_MAESTRO", "nombre": "tiene_espacio()", "pos": Vector2(20, 212), "hijos": ["SENSORES_COLOR"]},
		{"id": "SENSORES_COLOR", "nombre": "Sensores Color", "pos": Vector2(245, 212), "hijos": ["NAVEGACION_GPS"]},
		{"id": "NAVEGACION_GPS", "nombre": "GPS (pos_x/y)", "pos": Vector2(470, 212), "hijos": []},
	]
}


static func _puede_pagar(info: Dictionary, saldo_total: int, saldo_colores: Dictionary) -> bool:
	var cc: Dictionary = info.get("cost_colors", {})
	if not cc.is_empty() and not saldo_colores.is_empty():
		for col in cc.keys():
			if int(saldo_colores.get(col, 0)) < int(cc[col]):
				return false
		return true
	var costo: int = int(info.get("cost", 0))
	return saldo_total >= costo


static func _texto_costo_corto(info: Dictionary) -> String:
	var cc: Dictionary = info.get("cost_colors", {})
	if not cc.is_empty():
		var partes: Array[String] = []
		if int(cc.get("verde", 0)) > 0:
			partes.append("%dV" % int(cc["verde"]))
		if int(cc.get("morado", 0)) > 0:
			partes.append("%dM" % int(cc["morado"]))
		if int(cc.get("azul", 0)) > 0:
			partes.append("%dA" % int(cc["azul"]))
		if not partes.is_empty():
			return " · ".join(partes)
	var costo: int = int(info.get("cost", 0))
	return "%d Min." % costo


static func _tiene_costo(info: Dictionary) -> bool:
	var cc: Dictionary = info.get("cost_colors", {})
	if not cc.is_empty():
		for col in cc.keys():
			if int(cc[col]) > 0:
				return true
		return false
	return int(info.get("cost", 0)) > 0


static func renderizar_codemarket(
	destino: GridContainer,
	estados_items: Dictionary,
	minerales_nave: int,
	tab_actual: String,
	item_seleccionado: String,
	on_tab_selected: Callable,
	on_item_selected: Callable,
	on_refresh: Callable,
	saldo_colores: Dictionary = {},
	on_open_codice: Callable = Callable()
) -> void:
	if not is_instance_valid(destino):
		return

	destino.columns = 1
	destino.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for child in destino.get_children():
		destino.remove_child(child)
		child.queue_free()

	var raiz := VBoxContainer.new()
	raiz.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	raiz.size_flags_vertical = Control.SIZE_EXPAND_FILL
	raiz.add_theme_constant_override("separation", 10)
	destino.add_child(raiz)

	# 1. Barra superior de 3 pestañas estilo CodeMarket
	var barra_tabs := HBoxContainer.new()
	barra_tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	barra_tabs.add_theme_constant_override("separation", 12)
	raiz.add_child(barra_tabs)

	for tab_raw in TABS:
		var tab_nombre: String = str(tab_raw)
		var btn_tab := Button.new()
		btn_tab.text = tab_nombre
		btn_tab.custom_minimum_size = Vector2(150, 36)
		btn_tab.focus_mode = Control.FOCUS_NONE
		btn_tab.add_theme_font_size_override("font_size", 15)
		btn_tab.add_theme_color_override("font_color", TEXT)
		btn_tab.add_theme_color_override("font_hover_color", Color.WHITE)
		var es_activa: bool = (tab_nombre == tab_actual)
		var bg_tab: Color = GREEN_DARK if es_activa else TAB_INACTIVE
		var border_tab: Color = GREEN_BRIGHT if es_activa else GRAY_BORDER
		btn_tab.add_theme_stylebox_override("normal", _estilo(bg_tab, border_tab, 2, 8, 2))
		btn_tab.add_theme_stylebox_override("hover", _estilo(bg_tab.lightened(0.08), border_tab, 2, 8, 2))
		btn_tab.add_theme_stylebox_override("pressed", _estilo(bg_tab.darkened(0.08), border_tab, 2, 8, 0))
		btn_tab.pressed.connect(func():
			on_tab_selected.call(tab_nombre)
		)
		barra_tabs.add_child(btn_tab)

	# 2. Lienzo del árbol de nodos
	var marco_arbol := PanelContainer.new()
	marco_arbol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	marco_arbol.size_flags_vertical = Control.SIZE_EXPAND_FILL
	marco_arbol.custom_minimum_size = Vector2(0, 320)
	marco_arbol.add_theme_stylebox_override("panel", _estilo(CANVAS_BG, GRAY_BORDER, 2, 12, 0))
	raiz.add_child(marco_arbol)

	var scroll_arbol := ScrollContainer.new()
	scroll_arbol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_arbol.size_flags_vertical = Control.SIZE_EXPAND_FILL
	marco_arbol.add_child(scroll_arbol)

	var centrador := CenterContainer.new()
	centrador.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centrador.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_arbol.add_child(centrador)

	var lienzo := Control.new()
	lienzo.custom_minimum_size = Vector2(870, 305)
	centrador.add_child(lienzo)

	var nodos_tab: Array = ARBOL_TABS.get(tab_actual, [])
	var pos_por_id: Dictionary = {}
	for n_raw in nodos_tab:
		var n: Dictionary = n_raw
		pos_por_id[str(n["id"])] = n["pos"]

	var tamano_nodo := Vector2(146, 70)
	# Dibujar líneas conectoras primero (detrás de los nodos)
	for n_raw in nodos_tab:
		var n: Dictionary = n_raw
		var origen: Vector2 = n["pos"] + tamano_nodo * 0.5
		var hijos: Array = n.get("hijos", [])
		for hijo_raw in hijos:
			var hijo_id: String = str(hijo_raw)
			if pos_por_id.has(hijo_id):
				var fin: Vector2 = pos_por_id[hijo_id] + tamano_nodo * 0.5
				var linea := Line2D.new()
				linea.points = PackedVector2Array([origen, fin])
				linea.width = 3.0
				var info_hijo: Dictionary = estados_items.get(hijo_id, {})
				linea.default_color = GREEN if bool(info_hijo.get("unlocked", false)) else GRAY_BORDER
				lienzo.add_child(linea)

	# Dibujar nodos compactos (solo texto + estado/costo)
	var primer_id: String = str(nodos_tab[0]["id"]) if not nodos_tab.is_empty() else ""
	var id_activo: String = item_seleccionado
	if not pos_por_id.has(id_activo):
		id_activo = primer_id

	for n_raw in nodos_tab:
		var n: Dictionary = n_raw
		var item_id: String = str(n["id"])
		var info: Dictionary = estados_items.get(item_id, {
			"title": str(n["nombre"]),
			"desc": "Punto de partida del robot Spid.",
			"unlocked": true,
			"prereq": true,
			"cost": 0,
			"reason": "Inicial"
		})
		var desbloqueado: bool = bool(info.get("unlocked", false))
		var prereq: bool = bool(info.get("prereq", false))
		var tiene_precio: bool = _tiene_costo(info)
		var alcanzable: bool = _puede_pagar(info, minerales_nave, saldo_colores)
		var texto_precio: String = _texto_costo_corto(info)
		var es_seleccionado: bool = (item_id == id_activo)

		var card_bg: Color = CARD_LOCKED
		var borde_color: Color = GRAY_DARK_BORDER
		var estado_texto: String = "Bloqueado"
		var estado_bg: Color = Color("181F28")
		var estado_fg: Color = TEXT_MUTED

		if desbloqueado:
			card_bg = CARD_BOUGHT
			borde_color = GREEN
			estado_texto = "Comprado"
			estado_bg = Color("223C2A")
			estado_fg = GREEN_BRIGHT
		elif prereq and tiene_precio:
			if alcanzable:
				card_bg = CARD_READY
				borde_color = Color("CBD0D2")
				estado_texto = texto_precio
				estado_bg = Color("37404C")
				estado_fg = TEXT
			else:
				card_bg = CARD_READY_WAIT
				borde_color = GRAY_LIGHT
				estado_texto = texto_precio
				estado_bg = Color("2A313B")
				estado_fg = TEXT_MUTED
		elif not tiene_precio and not desbloqueado:
			estado_texto = str(info.get("reason", "Por misión"))

		if es_seleccionado:
			borde_color = TEXT

		var tarjeta := PanelContainer.new()
		tarjeta.position = n["pos"]
		tarjeta.custom_minimum_size = tamano_nodo
		tarjeta.size = tamano_nodo
		tarjeta.add_theme_stylebox_override("panel", _estilo(card_bg, borde_color, 3 if es_seleccionado else 2, 10, 3))
		lienzo.add_child(tarjeta)

		var btn_nodo := Button.new()
		btn_nodo.flat = true
		btn_nodo.focus_mode = Control.FOCUS_NONE
		btn_nodo.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn_nodo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		btn_nodo.pressed.connect(func():
			on_item_selected.call(item_id)
		)

		var vbox_n := VBoxContainer.new()
		vbox_n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox_n.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox_n.add_theme_constant_override("separation", 4)
		tarjeta.add_child(vbox_n)

		var lbl_nom := Label.new()
		lbl_nom.text = str(n["nombre"])
		lbl_nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl_nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl_nom.add_theme_font_size_override("font_size", 13)
		lbl_nom.add_theme_color_override("font_color", TEXT)
		lbl_nom.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox_n.add_child(lbl_nom)

		var badge := PanelContainer.new()
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_theme_stylebox_override("panel", _estilo(estado_bg, Color(0, 0, 0, 0), 0, 6, 0))
		var lbl_est := Label.new()
		lbl_est.text = estado_texto
		lbl_est.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl_est.add_theme_font_size_override("font_size", 11)
		lbl_est.add_theme_color_override("font_color", estado_fg)
		lbl_est.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_child(lbl_est)
		vbox_n.add_child(badge)

		tarjeta.add_child(btn_nodo)

	# 3. Panel inferior de detalle + botón de compra (estilo CodeMarket)
	var info_sel: Dictionary = estados_items.get(id_activo, {
		"title": "Base 1×1",
		"desc": "Punto de partida del robot Spid. Mina y transfiere minerales a la nave.",
		"unlocked": true,
		"prereq": true,
		"cost": 0,
		"reason": "Inicial"
	})

	var panel_det := PanelContainer.new()
	panel_det.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_det.custom_minimum_size = Vector2(0, 96)
	panel_det.add_theme_stylebox_override("panel", _estilo(DETAIL_BG, GRAY_BORDER, 2, 12, 2))
	raiz.add_child(panel_det)

	var hbox_det := HBoxContainer.new()
	hbox_det.add_theme_constant_override("separation", 18)
	panel_det.add_child(hbox_det)

	var vbox_txt := VBoxContainer.new()
	vbox_txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox_txt.add_theme_constant_override("separation", 4)
	hbox_det.add_child(vbox_txt)

	var lbl_t := Label.new()
	lbl_t.text = str(info_sel.get("title", id_activo))
	lbl_t.add_theme_font_size_override("font_size", 18)
	lbl_t.add_theme_color_override("font_color", TEXT)
	vbox_txt.add_child(lbl_t)

	var lbl_d := Label.new()
	lbl_d.text = str(info_sel.get("desc", ""))
	lbl_d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_d.add_theme_font_size_override("font_size", 13)
	lbl_d.add_theme_color_override("font_color", TEXT_MUTED)
	vbox_txt.add_child(lbl_d)

	var sel_unlocked: bool = bool(info_sel.get("unlocked", false))
	var sel_prereq: bool = bool(info_sel.get("prereq", false))
	var sel_tiene_costo: bool = _tiene_costo(info_sel)
	var sel_alcanzable: bool = _puede_pagar(info_sel, minerales_nave, saldo_colores)
	var sel_texto_costo: String = _texto_costo_corto(info_sel)
	var sel_reason: String = str(info_sel.get("reason", "Bloqueado"))
	var sel_fn: Callable = info_sel.get("fn", Callable())
	var sel_codice: String = str(info_sel.get("codice_id", ""))

	if not sel_codice.is_empty() and sel_unlocked and on_open_codice.is_valid():
		var btn_codice := Button.new()
		btn_codice.text = "Ver en Códice"
		btn_codice.custom_minimum_size = Vector2(150, 52)
		btn_codice.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn_codice.focus_mode = Control.FOCUS_NONE
		btn_codice.add_theme_font_size_override("font_size", 14)
		btn_codice.add_theme_color_override("font_color", TEXT)
		btn_codice.add_theme_stylebox_override("normal", _estilo(TAB_INACTIVE, GRAY_BORDER, 2, 10, 2))
		btn_codice.add_theme_stylebox_override("hover", _estilo(CARD_READY, Color("CBD0D2"), 2, 10, 2))
		btn_codice.pressed.connect(func():
			on_open_codice.call(sel_codice)
		)
		hbox_det.add_child(btn_codice)

	var btn_comprar := Button.new()
	btn_comprar.custom_minimum_size = Vector2(230, 52)
	btn_comprar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn_comprar.focus_mode = Control.FOCUS_NONE
	btn_comprar.add_theme_font_size_override("font_size", 15)
	btn_comprar.add_theme_color_override("font_color", TEXT)
	btn_comprar.add_theme_color_override("font_disabled_color", TEXT_MUTED)

	if sel_unlocked:
		btn_comprar.text = "Comprado"
		btn_comprar.disabled = true
		btn_comprar.add_theme_stylebox_override("disabled", _estilo(CARD_BOUGHT, GREEN, 2, 10, 0))
	elif not sel_prereq or not sel_tiene_costo:
		btn_comprar.text = sel_reason
		btn_comprar.disabled = true
		btn_comprar.add_theme_stylebox_override("disabled", _estilo(TAB_INACTIVE, GRAY_BORDER, 2, 10, 0))
	elif sel_alcanzable and sel_fn.is_valid():
		btn_comprar.text = "Comprar · %s" % sel_texto_costo
		btn_comprar.add_theme_stylebox_override("normal", _estilo(GREEN, GREEN_BRIGHT, 2, 10, 2))
		btn_comprar.add_theme_stylebox_override("hover", _estilo(GREEN_BRIGHT, Color.WHITE, 2, 10, 2))
		btn_comprar.add_theme_stylebox_override("pressed", _estilo(GREEN.darkened(0.1), GREEN_BRIGHT, 2, 10, 0))
		btn_comprar.pressed.connect(func():
			sel_fn.call()
			on_refresh.call()
		)
	else:
		btn_comprar.text = "Falta: %s" % sel_texto_costo
		btn_comprar.disabled = true
		btn_comprar.add_theme_stylebox_override("disabled", _estilo(TAB_INACTIVE, GRAY_BORDER, 2, 10, 0))

	hbox_det.add_child(btn_comprar)


static func _estilo(fondo: Color, borde: Color, borde_ancho: int = 2, radio: int = 10, padding: int = 4) -> StyleBoxFlat:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = fondo
	estilo.border_color = borde
	estilo.set_border_width_all(borde_ancho)
	estilo.set_corner_radius_all(radio)
	estilo.content_margin_left = 10 + padding
	estilo.content_margin_right = 10 + padding
	estilo.content_margin_top = 6 + padding
	estilo.content_margin_bottom = 6 + padding
	return estilo
