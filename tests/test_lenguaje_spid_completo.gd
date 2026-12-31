extends SceneTree
## Ejecutar con: Godot --headless --path . --script tests/test_lenguaje_spid_completo.gd

var executor: Node
var gestor: Node
var casos := 0
var fallos := 0
var comandos: Array = []
var sensores := {
	"hay_mineral": true,
	"tiene_espacio": true,
	"en_base": false
}


func _initialize() -> void:
	call_deferred("ejecutar_suite")


func ejecutar_suite() -> void:
	executor = root.get_node("CodeExecutor")
	gestor = root.get_node("GestorSintaxis")
	gestor.aplicar_sintaxis_desbloqueada({
		"for": true,
		"while": true,
		"if": true,
		"else": true,
		"in range": true,
		"tamano_mundo": true,
		"listas": true,
		"def": true,
		"parametros_def": true,
		"tiene_espacio": true,
	})

	# 1. Precedencia aritmética, paréntesis, módulo y negativos
	var r1 := await _ejecutar("x = 2 + 3 * 4\nspid.norte(x)")
	_verificar(r1.get("success", false) and comandos == [{"cmd": "norte", "steps": 14}], "precedencia 2 + 3 * 4 = 14")

	var r2 := await _ejecutar("x = (2 + 3) * 4\nspid.norte(x)")
	_verificar(r2.get("success", false) and comandos == [{"cmd": "norte", "steps": 20}], "paréntesis (2 + 3) * 4 = 20")

	var r3 := await _ejecutar("x = 10 % 3\nspid.norte(x)")
	_verificar(r3.get("success", false) and comandos == [{"cmd": "norte", "steps": 1}], "módulo 10 % 3 = 1")

	var r4 := await _ejecutar("x = -2 + 5\nspid.norte(x)")
	_verificar(r4.get("success", false) and comandos == [{"cmd": "norte", "steps": 3}], "negativo -2 + 5 = 3")

	# 2. Asignaciones compuestas (+=, -=, *=, //=, %=)
	var r5 := await _ejecutar("x = 1\nx += 4\nx -= 1\nx *= 2\nx //= 4\nspid.este(x)")
	_verificar(r5.get("success", false) and comandos == [{"cmd": "este", "steps": 2}], "asignaciones compuestas += -= *= //=")

	# 3. Condiciones compuestas (and, or, &, |, not) + comparaciones + elif
	sensores["hay_mineral"] = true
	sensores["tiene_espacio"] = true
	sensores["en_base"] = false
	var r6 := await _ejecutar(
		"x = 3\n" +
		"if x > 5 and spid.hay_mineral():\n" +
		"    spid.norte(1)\n" +
		"elif (x == 3 or x == 4) & spid.tiene_espacio() and not spid.en_base():\n" +
		"    spid.sur(2)\n" +
		"else:\n" +
		"    spid.oeste(1)"
	)
	_verificar(r6.get("success", false) and comandos == [{"cmd": "sur", "steps": 2}], "elif con and, &, or, not y paréntesis")

	# 4. While con comparaciones de variables y and
	var r7 := await _ejecutar(
		"i = 0\n" +
		"limite = 3\n" +
		"while i < limite and spid.tiene_espacio():\n" +
		"    i += 1\n" +
		"    spid.norte(i)"
	)
	_verificar(
		r7.get("success", false)
		and comandos == [
			{"cmd": "norte", "steps": 1},
			{"cmd": "norte", "steps": 2},
			{"cmd": "norte", "steps": 3}
		],
		"while con variable < limite y and"
	)

	# 5. Listas: append, pop, len, indexación y modificación por índice
	var r8 := await _ejecutar(
		"ruta = [\"norte\", \"este\"]\n" +
		"ruta.append(\"sur\")\n" +
		"ruta[0] = \"oeste\"\n" +
		"spid.mover(ruta[0])\n" +
		"spid.mover(ruta[-1])\n" +
		"spid.norte(len(ruta))\n" +
		"ruta.pop()\n" +
		"spid.sur(len(ruta))"
	)
	_verificar(
		r8.get("success", false)
		and comandos == [
			{"cmd": "oeste", "steps": 1},
			{"cmd": "sur", "steps": 1},
			{"cmd": "norte", "steps": 3},
			{"cmd": "sur", "steps": 2}
		],
		"listas: append, pop, len, índice positivo/negativo y asignación por índice"
	)

	# 6. range(inicio, fin), range(inicio, fin, paso), break y continue
	var r9 := await _ejecutar(
		"for i in range(1, 6):\n" +
		"    if i % 2 == 0:\n" +
		"        continue\n" +
		"    if i == 5:\n" +
		"        break\n" +
		"    spid.este(i)"
	)
	_verificar(
		r9.get("success", false)
		and comandos == [
			{"cmd": "este", "steps": 1},
			{"cmd": "este", "steps": 3}
		],
		"for con range(1, 6), continue y break"
	)

	# 7. def con parámetros, bucle interno, if y return temprano
	var r10 := await _ejecutar(
		"def patrullar(pasos):\n" +
		"    if pasos <= 0:\n" +
		"        return\n" +
		"    for k in range(1, pasos + 1):\n" +
		"        spid.norte(k)\n" +
		"patrullar(0)\n" +
		"patrullar(2)"
	)
	_verificar(
		r10.get("success", false)
		and comandos == [
			{"cmd": "norte", "steps": 1},
			{"cmd": "norte", "steps": 2}
		],
		"def con return temprano y for interno"
	)

	# 8. Errores esperados (break/continue fuera de bucle, return fuera de def, índice fuera de rango)
	for bad in [
		"break",
		"continue",
		"return 1",
		"x = 10 // 0",
		"a = [1, 2]\nspid.norte(a[5])"
	]:
		var rb := await _ejecutar(bad)
		_verificar(not rb.get("success", false), "rechaza código inválido: %s" % bad.replace("\n", " | "))

	# 9. Progresión en GestorSintaxis (bloqueo antes de comprar la fase)
	gestor.aplicar_sintaxis_desbloqueada({})
	_verificar(not gestor.validar_codigo("if spid.hay_mineral():\n    spid.minar()\nelif True:\n    spid.norte()"), "elif bloqueado sin 'if'")
	_verificar(not gestor.validar_codigo("if True and False:\n    spid.norte()"), "and bloqueado sin 'if'")
	_verificar(not gestor.validar_codigo("while True:\n    break"), "break bloqueado sin 'tamano_mundo'")
	_verificar(not gestor.validar_codigo("x = len(ruta)"), "len() bloqueado sin 'listas'")
	_verificar(not gestor.validar_codigo("def f():\n    return"), "return bloqueado sin 'def'")
	_verificar(gestor.validar_codigo("# comentario con for if and or def\nspid.norte()"), "ignora palabras reservadas dentro de comentarios")

	gestor.desbloquear_sintaxis("if")
	gestor.desbloquear_sintaxis("else")
	_verificar(gestor.validar_codigo("if spid.hay_mineral() and not spid.en_base():\n    spid.minar()\nelif True or False:\n    spid.norte()"), "elif, and y or permitidos al desbloquear 'if'")

	gestor.desbloquear_sintaxis("for")
	gestor.desbloquear_sintaxis("in range")
	gestor.desbloquear_sintaxis("while")

	# 10. Caso for + while con minerales_en_nave < 50 + if con and/or, y error claro con '='
	var r_igual := await _ejecutar("while spid.minerales_en_nave() = 50:\n    spid.norte()")
	_verificar(not r_igual.get("success", false) and "==" in str(r_igual.get("error_message", "")), "detecta '=' en lugar de '==' en condición")

	var r_combo := await _ejecutar(
		"for i in range(2):\n" +
		"    if spid.hay_mineral() and not spid.en_base():\n" +
		"        spid.norte()\n" +
		"    elif spid.hay_mineral() or spid.en_base():\n" +
		"        spid.sur()"
	)
	_verificar(r_combo.get("success", false) and comandos == [{"cmd": "norte", "steps": 1}, {"cmd": "norte", "steps": 1}], "for + if/elif con and/or funciona con sintaxis de Sector 3x3")

	var comp_while_for: Dictionary = executor.compilar_programa(
		"for i in range(2):\n" +
		"    while spid.minerales_en_nave() < 50 and (spid.hay_mineral() or not spid.en_base()):\n" +
		"        spid.norte()"
	)
	_verificar(comp_while_for.get("ok", false), "for + while con minerales_en_nave() < 50 and/or compila correctamente")

	# 11. Sensores espaciales pos_x() y pos_y() y sensores de minerales por color
	var r_pos := await _ejecutar(
		"if spid.pos_x() == 0 and spid.pos_y() == 0:\n" +
		"    spid.norte(1)"
	)
	_verificar(r_pos.get("success", false) and comandos == [{"cmd": "norte", "steps": 1}], "spid.pos_x() y spid.pos_y() evaluables en condiciones")

	var r_col := await _ejecutar(
		"if spid.tipo_mineral() == \"ninguno\" and not spid.puede_minar() and spid.verdes_en_nave() >= 0 and spid.morados_en_nave() >= 0 and spid.azules_en_nave() >= 0:\n" +
		"    spid.este(1)"
	)
	_verificar(r_col.get("success", false) and comandos == [{"cmd": "este", "steps": 1}], "spid.tipo_mineral(), puede_minar() y contadores por color en nave evaluables")

	var spid_script = load("res://script/spid.gd")
	_verificar(spid_script.nivel_taladro_requerido("verde") == 0 and spid_script.nivel_taladro_requerido("morado") == 1 and spid_script.nivel_taladro_requerido("azul") == 2, "requisitos de potencia de taladro por color (0/1/2)")

	gestor.desbloquear_sintaxis("tamano_mundo")
	_verificar(gestor.validar_codigo("for i in range(3):\n    break"), "break permitido al desbloquear 'tamano_mundo'")

	gestor.desbloquear_sintaxis("listas")
	_verificar(gestor.validar_codigo("ruta = [\"norte\"]\nruta.append(\"sur\")\nx = len(ruta)"), "listas/append/len permitidos al desbloquear 'listas'")

	gestor.desbloquear_sintaxis("def")
	_verificar(gestor.validar_codigo("def f():\n    return"), "return permitido al desbloquear 'def'")

	if fallos > 0:
		printerr("FALLARON %d de %d comprobaciones." % [fallos, casos])
		quit(1)
		return

	print("OK: %d comprobaciones del lenguaje Spid completo pasaron." % casos)
	quit()


func _ejecutar(codigo: String) -> Dictionary:
	comandos.clear()
	return await executor.ejecutar_codigo(codigo, _comando, _condicion)


func _comando(cmd: String, pasos: int) -> Dictionary:
	comandos.append({"cmd": cmd, "steps": pasos})
	return {"ok": true, "steps_completed": pasos, "minerals_collected": 0, "minerals_transferred": 0}


func _condicion(expr: String) -> bool:
	var limpia := expr.strip_edges().to_lower().replace(" ", "")
	if limpia in ["true"]:
		return true
	if limpia in ["false"]:
		return false
	if limpia in ["spid.hay_mineral()", "hay_mineral()"]:
		return bool(sensores["hay_mineral"])
	if limpia in ["spid.tiene_espacio()", "tiene_espacio()"]:
		return bool(sensores["tiene_espacio"])
	if limpia in ["spid.en_base()", "en_base()"]:
		return bool(sensores["en_base"])
	return false


func _verificar(condicion: bool, descripcion: String) -> void:
	casos += 1
	if not condicion:
		fallos += 1
		printerr("FALLO: %s" % descripcion)
