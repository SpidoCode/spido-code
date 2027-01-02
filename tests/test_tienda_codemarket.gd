extends SceneTree
## Ejecutar con: Godot --headless --path . --script tests/test_tienda_codemarket.gd

const TiendaLayoutScript = preload("res://script/tienda_layout.gd")

var casos := 0
var fallos := 0
var tab_actual := "Terreno"
var item_sel := "EXPANSION_1"


func _initialize() -> void:
	call_deferred("ejecutar")


func ejecutar() -> void:
	# 1. Verificar compilación de interfaz y fixture
	var ui = load("res://tests/fixtures/interfaz_sin_guardado.gd").new()
	_verificar(ui != null, "interfaz_sin_guardado e interfaz.gd compilan con TiendaLayout")

	# 2. Verificar renderizado de las 3 pestañas estilo CodeMarket
	var grid := GridContainer.new()
	var refrescos := 0
	var estados := {
		"BASE_1X1": {"title": "Base 1×1", "desc": "Base", "cost": 0, "unlocked": true, "prereq": true, "reason": "Inicial"},
		"EXPANSION_1": {"title": "Corredor 1×3", "desc": "Expansión 1", "cost": 1, "unlocked": false, "prereq": true, "reason": "Disponible", "fn": func(): refrescos += 1},
		"MINERIA_RAPIDA": {"title": "Minería Rápida", "desc": "1s", "cost": 15, "unlocked": false, "prereq": true, "reason": "Disponible"},
		"BUCLE_WHILE": {"title": "Bucle While", "desc": "While", "cost": 0, "unlocked": true, "prereq": false, "reason": "Por misión"},
	}

	for tab in ["Terreno", "Hardware", "Código"]:
		tab_actual = tab
		TiendaLayoutScript.renderizar_codemarket(
			grid,
			estados,
			10,
			tab_actual,
			item_sel,
			func(t: String): tab_actual = t,
			func(i: String): item_sel = i,
			func(): refrescos += 1
		)
		_verificar(grid.get_child_count() == 1, "renderizar_codemarket crea raíz para pestaña %s" % tab)
		var raiz: VBoxContainer = grid.get_child(0)
		_verificar(raiz.get_child_count() == 3, "pestaña %s tiene barra de tabs + árbol + detalle" % tab)
		var barra_tabs: HBoxContainer = raiz.get_child(0)
		_verificar(barra_tabs.get_child_count() == 3, "barra superior tiene 3 pestañas (Terreno, Hardware, Código)")

	# 3. Verificar compra y persistencia de Hardware por niveles con costos combinados por color
	ui.nave_colores = {"verde": 200, "morado": 50, "azul": 20}
	ui.minerales_nave = 270
	ui._comprar_hardware("spid_capacity")
	ui._comprar_hardware("ship_capacity")
	ui._comprar_hardware("refinery_mult")
	_verificar(ui.CAPACIDAD_SPID == 20, "spid_capacity Nv.1 sube CAPACIDAD_SPID a 20")
	_verificar(ui.CAPACIDAD_NAVE == 250, "ship_capacity Nv.1 sube CAPACIDAD_NAVE a 250")
	_verificar(is_equal_approx(ui.multiplicador_refinado, 1.25), "refinery_mult Nv.1 sube multiplicador a 1.25x")
	_verificar(int(ui.nave_colores["verde"]) == 115 and int(ui.nave_colores["morado"]) == 40, "descuenta correctamente verdes y morados por separado")
	var guardado: Dictionary = ui.get_progress_state()
	var hw_guardado: Dictionary = guardado.get("hardware_upgrades", {})
	_verificar(int(hw_guardado.get("spid_capacity", 0)) == 1 and int(hw_guardado.get("ship_capacity", 0)) == 1 and int(hw_guardado.get("refinery_mult", 0)) == 1, "hardware_upgrades persiste todos los niveles")
	_verificar(guardado.get("minerals_by_color", {}).get("morado", -1) == 40, "minerals_by_color persiste el inventario por color")

	# 4. Verificar separación Potencia de Taladro vs Velocidad de Taladro
	ui._comprar_hardware("drill_tier")
	ui._comprar_hardware("drill_speed")
	var hw_taladro: Dictionary = ui.get_progress_state().get("hardware_upgrades", {})
	_verificar(int(hw_taladro.get("drill_tier", 0)) == 1 and int(hw_taladro.get("drill_speed", 0)) == 1, "drill_tier y drill_speed se compran y persisten por separado")
	_verificar(int(ui.nave_colores["verde"]) == 75, "descuenta 25 verdes de Potencia Nv.1 y 15 verdes de Velocidad Nv.1")

	# 5. Verificar árbol completo de pestaña Código (11 nodos hasta Protocolo Maestro, Sensores de Color y GPS)
	var nodos_codigo: Array = TiendaLayoutScript.ARBOL_TABS.get("Código", [])
	var ids_codigo: Array[String] = []
	for n in nodos_codigo:
		ids_codigo.append(str(n.get("id", "")))
	_verificar(
		ids_codigo.size() == 11
		and "PROTOCOLO_MAESTRO" in ids_codigo
		and "SENSORES_COLOR" in ids_codigo
		and "NAVEGACION_GPS" in ids_codigo,
		"pestaña Código incluye progresión completa hasta tiene_espacio(), Sensores de Color y GPS"
	)

	# Limpieza de memoria para evitar leaked instances
	for c in grid.get_children():
		c.free()
	grid.free()
	if ui != null:
		ui.free()

	if fallos > 0:
		printerr("FALLARON %d de %d comprobaciones." % [fallos, casos])
		quit(1)
		return

	print("OK: %d comprobaciones de tienda estilo CodeMarket pasaron." % casos)
	quit()


func _verificar(condicion: bool, desc: String) -> void:
	casos += 1
	if not condicion:
		fallos += 1
		printerr("FALLO: %s" % desc)
