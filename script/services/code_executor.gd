extends Node

signal ejecucion_iniciada(codigo: String)
signal linea_iniciada(numero: int, contenido: String)
signal linea_finalizada(numero: int, contenido: String)
signal error_detectado(error: Dictionary)
signal ejecucion_finalizada(resultado: Dictionary)
signal progreso_actualizado(resultado: Dictionary)
signal paso_esperando(numero: int, contenido: String)
signal _avanzar_paso_solicitado

var ejecutando: bool = false
var detener_solicitado: bool = false
var modo_paso_a_paso: bool = false
var esperando_paso: bool = false
var _tiempo_inicio_msec : float = 0.0
var _objective_id_at_start: String = ""
var _objective_completed_at_start: bool = false

const PALABRAS_RESERVADAS := [
	"spid", "for", "while", "if", "elif", "else", "in", "range",
	"not", "and", "or", "true", "false", "True", "False", "def",
	"break", "continue", "return", "len"
]
const MAX_FOR_ITER := 50
const MAX_CODE_LENGTH := 16000
const SENSORES_SIN_PARENTESIS := [
	"spid.hay_mineral", "hay_mineral",
	"spid.tiene_espacio", "tiene_espacio",
	"spid.en_base", "en_base",
	"spid.minerales_en_nave", "minerales_en_nave",
	"spid.minerales_en_spid", "minerales_en_spid",
	"spid.minerales_en_rover", "minerales_en_rover",
	"spid.tamano_mundo", "tamano_mundo",
	"spid.valor_mineral", "valor_mineral",
	"spid.tipo_mineral", "tipo_mineral",
	"spid.puede_minar", "puede_minar",
	"spid.verdes_en_nave", "verdes_en_nave",
	"spid.morados_en_nave", "morados_en_nave",
	"spid.azules_en_nave", "azules_en_nave",
	"spid.pos_x", "pos_x",
	"spid.pos_y", "pos_y"
]

func _es_identificador_valido(nombre: String) -> bool:
	var regex := RegEx.new()
	if regex.compile("^[A-Za-z_][A-Za-z0-9_]*$") != OK:
		return false
	return regex.search(nombre) != null and nombre not in PALABRAS_RESERVADAS


func _es_lista_valida(expr: String) -> bool:
	var limpia := expr.strip_edges()
	return limpia.begins_with("[") and limpia.ends_with("]")


func _dividir_por_comas_nivel_cero(texto: String) -> Array[String]:
	var partes: Array[String] = []
	var actual := ""
	var prof_par := 0
	var prof_cor := 0
	var comilla := ""
	for i in range(texto.length()):
		var c := texto[i]
		if not comilla.is_empty():
			actual += c
			if c == comilla and (i == 0 or texto[i - 1] != "\\"):
				comilla = ""
			continue
		if c == '"' or c == "'":
			comilla = c
			actual += c
		elif c == "(":
			prof_par += 1
			actual += c
		elif c == ")":
			prof_par -= 1
			actual += c
		elif c == "[":
			prof_cor += 1
			actual += c
		elif c == "]":
			prof_cor -= 1
			actual += c
		elif c == "," and prof_par == 0 and prof_cor == 0:
			partes.append(actual.strip_edges())
			actual = ""
		else:
			actual += c
	if not actual.strip_edges().is_empty() or not partes.is_empty():
		partes.append(actual.strip_edges())
	return partes


func _parsear_elementos_lista(expr: String) -> Array:
	var limpia := expr.strip_edges()
	if not (limpia.begins_with("[") and limpia.ends_with("]")):
		return []
	var contenido := limpia.substr(1, limpia.length() - 2).strip_edges()
	if contenido.is_empty():
		return []
	var items := _dividir_por_comas_nivel_cero(contenido)
	var res: Array = []
	for item in items:
		var it := item.strip_edges()
		if (it.begins_with('"') and it.ends_with('"')) or (it.begins_with("'") and it.ends_with("'")):
			res.append(it.substr(1, it.length() - 2))
		elif it.is_valid_int():
			res.append(int(it))
		elif it in ["True", "true"]:
			res.append(true)
		elif it in ["False", "false"]:
			res.append(false)
		else:
			res.append(it)
	return res


func _parentesis_envuelven(texto: String) -> bool:
	if not (texto.begins_with("(") and texto.ends_with(")")):
		return false
	var prof := 0
	var comilla := ""
	for i in range(texto.length()):
		var c := texto[i]
		if not comilla.is_empty():
			if c == comilla and (i == 0 or texto[i - 1] != "\\"):
				comilla = ""
			continue
		if c == '"' or c == "'":
			comilla = c
		elif c == "(":
			prof += 1
		elif c == ")":
			prof -= 1
			if prof == 0 and i < texto.length() - 1:
				return false
	return prof == 0


func _buscar_operador_aritmetico_nivel_cero(texto: String, ops: Array[String]) -> Dictionary:
	var prof_par := 0
	var prof_cor := 0
	var comilla := ""
	for i in range(texto.length() - 1, -1, -1):
		var c := texto[i]
		if not comilla.is_empty():
			if c == comilla and (i == 0 or texto[i - 1] != "\\"):
				comilla = ""
			continue
		if c == '"' or c == "'":
			comilla = c
			continue
		if c == ")":
			prof_par += 1
			continue
		if c == "(":
			prof_par -= 1
			continue
		if c == "]":
			prof_cor += 1
			continue
		if c == "[":
			prof_cor -= 1
			continue
		if prof_par != 0 or prof_cor != 0:
			continue

		for op in ops:
			var len_op := op.length()
			if i - len_op + 1 < 0:
				continue
			if texto.substr(i - len_op + 1, len_op) == op:
				var pos := i - len_op + 1
				# Evitar confundir '-' unario con '-' binario
				if op == "-" or op == "+":
					var antes := texto.substr(0, pos).strip_edges()
					if antes.is_empty():
						continue
					var ultimo := antes[antes.length() - 1]
					if ultimo in ["+", "-", "*", "/", "%", "(", "[", ","]:
						continue
				return {"found": true, "op": op, "pos": pos}
	return {"found": false}


func _extraer_acceso_indice(texto: String) -> Dictionary:
	if not texto.ends_with("]"):
		return {"ok": false}
	var prof := 0
	var comilla := ""
	var pos_apertura := -1
	for i in range(texto.length() - 1, -1, -1):
		var c := texto[i]
		if not comilla.is_empty():
			if c == comilla and (i == 0 or texto[i - 1] != "\\"):
				comilla = ""
			continue
		if c == '"' or c == "'":
			comilla = c
		elif c == "]":
			prof += 1
		elif c == "[":
			prof -= 1
			if prof == 0:
				pos_apertura = i
				break
	if pos_apertura <= 0:
		return {"ok": false}
	var nombre := texto.substr(0, pos_apertura).strip_edges()
	var idx_expr := texto.substr(pos_apertura + 1, texto.length() - pos_apertura - 2).strip_edges()
	if not _es_identificador_valido(nombre) or idx_expr.is_empty():
		return {"ok": false}
	return {"ok": true, "nombre": nombre, "idx_expr": idx_expr}


func _es_expresion_valida(expr: String) -> bool:
	var limpia := expr.strip_edges()
	if limpia.is_empty():
		return false
	if _parentesis_envuelven(limpia):
		return _es_expresion_valida(limpia.substr(1, limpia.length() - 2))
	if (limpia.begins_with('"') and limpia.ends_with('"') and limpia.length() >= 2) or (limpia.begins_with("'") and limpia.ends_with("'") and limpia.length() >= 2):
		return true
	if limpia in ["True", "False", "true", "false"]:
		return true
	if limpia.is_valid_int():
		return true

	var suma_res := _buscar_operador_aritmetico_nivel_cero(limpia, ["+", "-"])
	if suma_res["found"]:
		var izq := limpia.substr(0, suma_res["pos"])
		var der := limpia.substr(suma_res["pos"] + suma_res["op"].length())
		return _es_expresion_valida(izq) and _es_expresion_valida(der)

	var mult_res := _buscar_operador_aritmetico_nivel_cero(limpia, ["//", "*", "%"])
	if mult_res["found"]:
		var izq := limpia.substr(0, mult_res["pos"])
		var der := limpia.substr(mult_res["pos"] + mult_res["op"].length())
		return _es_expresion_valida(izq) and _es_expresion_valida(der)

	if limpia.begins_with("-") and limpia.length() > 1:
		return _es_expresion_valida(limpia.substr(1))

	if limpia.begins_with("len(") and limpia.ends_with(")"):
		var arg_len := limpia.substr(4, limpia.length() - 5).strip_edges()
		return _es_identificador_valido(arg_len) or _es_lista_valida(arg_len) or _es_expresion_valida(arg_len)

	var idx_info := _extraer_acceso_indice(limpia)
	if idx_info["ok"]:
		return _es_expresion_valida(idx_info["idx_expr"])

	if _es_identificador_valido(limpia):
		return true

	var limpia_lower := limpia.to_lower().replace(" ", "")
	if limpia_lower in [
		"spid.tamano_mundo()", "tamano_mundo()",
		"spid.minerales_en_nave()", "minerales_en_nave()",
		"spid.minerales_en_spid()", "minerales_en_spid()",
		"spid.minerales_en_rover()", "minerales_en_rover()",
		"spid.hay_mineral()", "hay_mineral()",
		"spid.tiene_espacio()", "tiene_espacio()",
		"spid.en_base()", "en_base()",
		"spid.valor_mineral()", "valor_mineral()",
		"spid.tipo_mineral()", "tipo_mineral()",
		"spid.puede_minar()", "puede_minar()",
		"spid.verdes_en_nave()", "verdes_en_nave()",
		"spid.morados_en_nave()", "morados_en_nave()",
		"spid.azules_en_nave()", "azules_en_nave()",
		"spid.pos_x()", "pos_x()",
		"spid.pos_y()", "pos_y()"
	]:
		return true
	return false


func _evaluar_expresion(expr: String, variables_env: Dictionary, resultado: Dictionary, evaluar_condicion: Callable = Callable()) -> Dictionary:
	var limpia := expr.strip_edges()
	if limpia.is_empty():
		return {"ok": false, "message": "Expresión vacía."}

	if _parentesis_envuelven(limpia):
		return _evaluar_expresion(limpia.substr(1, limpia.length() - 2), variables_env, resultado, evaluar_condicion)

	# 0. Literal string o booleano
	if (limpia.begins_with('"') and limpia.ends_with('"') and limpia.length() >= 2) or (limpia.begins_with("'") and limpia.ends_with("'") and limpia.length() >= 2):
		return {"ok": true, "val": limpia.substr(1, limpia.length() - 2)}
	if limpia in ["True", "true"]:
		return {"ok": true, "val": true}
	if limpia in ["False", "false"]:
		return {"ok": true, "val": false}

	# 1. Operadores de suma/resta (nivel de precedencia más bajo)
	var suma_res := _buscar_operador_aritmetico_nivel_cero(limpia, ["+", "-"])
	if suma_res["found"]:
		var op: String = suma_res["op"]
		var izq_s := limpia.substr(0, suma_res["pos"])
		var der_s := limpia.substr(suma_res["pos"] + op.length())
		var izq := _evaluar_expresion(izq_s, variables_env, resultado, evaluar_condicion)
		if not izq.get("ok", false):
			return izq
		var der := _evaluar_expresion(der_s, variables_env, resultado, evaluar_condicion)
		if not der.get("ok", false):
			return der
		if op == "+":
			if izq["val"] is String or der["val"] is String:
				return {"ok": true, "val": str(izq["val"]) + str(der["val"])}
			return {"ok": true, "val": int(izq["val"]) + int(der["val"])}
		return {"ok": true, "val": int(izq["val"]) - int(der["val"])}

	# 2. Operadores de multiplicación/división entera/módulo
	var mult_res := _buscar_operador_aritmetico_nivel_cero(limpia, ["//", "*", "%"])
	if mult_res["found"]:
		var op: String = mult_res["op"]
		var izq_s := limpia.substr(0, mult_res["pos"])
		var der_s := limpia.substr(mult_res["pos"] + op.length())
		var izq := _evaluar_expresion(izq_s, variables_env, resultado, evaluar_condicion)
		if not izq.get("ok", false):
			return izq
		var der := _evaluar_expresion(der_s, variables_env, resultado, evaluar_condicion)
		if not der.get("ok", false):
			return der
		if op == "*":
			return {"ok": true, "val": int(izq["val"]) * int(der["val"])}
		var divisor: int = int(der["val"])
		if divisor == 0:
			return {"ok": false, "message": "División por cero no permitida."}
		if op == "//":
			return {"ok": true, "val": floori(float(izq["val"]) / float(divisor))}
		return {"ok": true, "val": int(izq["val"]) % divisor}

	# 3. Operador unario negativo
	if limpia.begins_with("-") and limpia.length() > 1:
		var resto := limpia.substr(1).strip_edges()
		if resto.is_valid_int():
			return {"ok": true, "val": -int(resto)}
		var sub := _evaluar_expresion(resto, variables_env, resultado, evaluar_condicion)
		if not sub.get("ok", false):
			return sub
		return {"ok": true, "val": -int(sub["val"])}

	# 4. Función len(...)
	if limpia.begins_with("len(") and limpia.ends_with(")"):
		var arg_len := limpia.substr(4, limpia.length() - 5).strip_edges()
		if _es_lista_valida(arg_len):
			return {"ok": true, "val": _parsear_elementos_lista(arg_len).size()}
		var res_len := _evaluar_expresion(arg_len, variables_env, resultado, evaluar_condicion)
		if not res_len.get("ok", false):
			return res_len
		var val_len = res_len["val"]
		if val_len is Array:
			return {"ok": true, "val": val_len.size()}
		if val_len is String:
			return {"ok": true, "val": val_len.length()}
		return {"ok": false, "message": "len() solo se puede usar con listas o textos."}

	# 5. Acceso por índice lista[i]
	var idx_info := _extraer_acceso_indice(limpia)
	if idx_info["ok"]:
		var nombre_lista: String = idx_info["nombre"]
		if not variables_env.has(nombre_lista):
			return {"ok": false, "message": "La lista '" + nombre_lista + "' no ha sido definida."}
		var contenedor = variables_env[nombre_lista]
		if not (contenedor is Array):
			return {"ok": false, "message": "'" + nombre_lista + "' no es una lista indexable."}
		if resultado.has("variables_used") and nombre_lista not in resultado["variables_used"]:
			resultado["variables_used"].append(nombre_lista)
		var res_idx := _evaluar_expresion(idx_info["idx_expr"], variables_env, resultado, evaluar_condicion)
		if not res_idx.get("ok", false):
			return res_idx
		var idx: int = int(res_idx["val"])
		var arr: Array = contenedor
		if idx < 0:
			idx = arr.size() + idx
		if idx < 0 or idx >= arr.size():
			return {"ok": false, "message": "Índice %d fuera de rango para la lista '%s' (tamaño %d)." % [int(res_idx["val"]), nombre_lista, arr.size()]}
		return {"ok": true, "val": arr[idx]}

	# 6. Literal entero
	if limpia.is_valid_int():
		return {"ok": true, "val": int(limpia)}

	# 7. Variable del entorno
	if variables_env.has(limpia):
		if resultado.has("variables_used") and limpia not in resultado["variables_used"]:
			resultado["variables_used"].append(limpia)
		return {"ok": true, "val": variables_env[limpia]}

	# 8. Métodos de telemetría de Spid
	var limpia_lower := limpia.to_lower().replace(" ", "")
	if limpia_lower in ["spid.tamano_mundo()", "tamano_mundo()"]:
		var val := 3
		var root := Engine.get_main_loop() as SceneTree
		if root != null and root.current_scene != null:
			var spid = root.current_scene.find_child("Spid", true, false)
			if spid != null and spid.has_method("tamano_mundo"):
				val = spid.tamano_mundo()
		if resultado.has("variables_used") and "spid.tamano_mundo()" not in resultado["variables_used"]:
			resultado["variables_used"].append("spid.tamano_mundo()")
		return {"ok": true, "val": val}

	if limpia_lower in ["spid.minerales_en_nave()", "minerales_en_nave()"]:
		var val := 0
		var root := Engine.get_main_loop() as SceneTree
		if root != null and root.current_scene != null:
			var interfaz = root.current_scene.get_node_or_null("CanvasLayer")
			if interfaz != null and "minerales_nave" in interfaz:
				val = int(interfaz.minerales_nave)
			elif MissionService != null and MissionService.has_method("_obtener_minerales_nave"):
				val = MissionService._obtener_minerales_nave()
		return {"ok": true, "val": val}

	if limpia_lower in [
		"spid.minerales_en_spid()", "minerales_en_spid()",
		"spid.minerales_en_rover()", "minerales_en_rover()"
	]:
		var val := 0
		var root := Engine.get_main_loop() as SceneTree
		if root != null and root.current_scene != null:
			var spid = root.current_scene.find_child("Spid", true, false)
			if spid != null:
				if spid.has_method("minerales_en_spid"):
					val = spid.minerales_en_spid()
				elif spid.has_method("minerales_en_rover"):
					val = spid.minerales_en_rover()
		return {"ok": true, "val": val}

	if limpia_lower in ["spid.valor_mineral()", "valor_mineral()"]:
		var val := 0
		var root := Engine.get_main_loop() as SceneTree
		if root != null and root.current_scene != null:
			var spid = root.current_scene.find_child("Spid", true, false)
			if spid != null and spid.has_method("valor_mineral"):
				val = spid.valor_mineral()
		return {"ok": true, "val": val}

	if limpia_lower in ["spid.tipo_mineral()", "tipo_mineral()"]:
		var val := "ninguno"
		var root := Engine.get_main_loop() as SceneTree
		if root != null and root.current_scene != null:
			var spid = root.current_scene.find_child("Spid", true, false)
			if spid != null and spid.has_method("tipo_mineral"):
				val = spid.tipo_mineral()
		return {"ok": true, "val": val}

	if limpia_lower in ["spid.puede_minar()", "puede_minar()"]:
		var val := false
		var root := Engine.get_main_loop() as SceneTree
		if root != null and root.current_scene != null:
			var spid = root.current_scene.find_child("Spid", true, false)
			if spid != null and spid.has_method("puede_minar"):
				val = spid.puede_minar()
		return {"ok": true, "val": val}

	if limpia_lower in ["spid.verdes_en_nave()", "verdes_en_nave()", "spid.morados_en_nave()", "morados_en_nave()", "spid.azules_en_nave()", "azules_en_nave()"]:
		var val := 0
		var root := Engine.get_main_loop() as SceneTree
		if root != null and root.current_scene != null:
			var interfaz = root.current_scene.get_node_or_null("CanvasLayer")
			if interfaz != null and "nave_colores" in interfaz:
				if "verdes" in limpia_lower:
					val = int(interfaz.nave_colores.get("verde", 0))
				elif "morados" in limpia_lower:
					val = int(interfaz.nave_colores.get("morado", 0))
				else:
					val = int(interfaz.nave_colores.get("azul", 0))
		return {"ok": true, "val": val}

	if limpia_lower in ["spid.pos_x()", "pos_x()"]:
		var val := 0
		var root := Engine.get_main_loop() as SceneTree
		if root != null and root.current_scene != null:
			var spid = root.current_scene.find_child("Spid", true, false)
			if spid != null and spid.has_method("pos_x"):
				val = spid.pos_x()
		return {"ok": true, "val": val}

	if limpia_lower in ["spid.pos_y()", "pos_y()"]:
		var val := 0
		var root := Engine.get_main_loop() as SceneTree
		if root != null and root.current_scene != null:
			var spid = root.current_scene.find_child("Spid", true, false)
			if spid != null and spid.has_method("pos_y"):
				val = spid.pos_y()
		return {"ok": true, "val": val}

	if limpia_lower in ["spid.hay_mineral()", "hay_mineral()", "spid.tiene_espacio()", "tiene_espacio()", "spid.en_base()", "en_base()"]:
		if evaluar_condicion.is_valid():
			var b: bool = bool(evaluar_condicion.call(limpia))
			return {"ok": true, "val": b}
		return {"ok": true, "val": false}

	return {"ok": false, "message": "La variable o identificador '" + limpia + "' no ha sido definida."}


func _buscar_operador_logico_nivel_cero(texto: String, palabras: Array[String], simbolos: Array[String]) -> Dictionary:
	var prof_par := 0
	var prof_cor := 0
	var comilla := ""
	for i in range(texto.length() - 1, -1, -1):
		var c := texto[i]
		if not comilla.is_empty():
			if c == comilla and (i == 0 or texto[i - 1] != "\\"):
				comilla = ""
			continue
		if c == '"' or c == "'":
			comilla = c
			continue
		if c == ")":
			prof_par += 1
			continue
		if c == "(":
			prof_par -= 1
			continue
		if c == "]":
			prof_cor += 1
			continue
		if c == "[":
			prof_cor -= 1
			continue
		if prof_par != 0 or prof_cor != 0:
			continue

		for sim in simbolos:
			var len_s := sim.length()
			var pos_s := i - len_s + 1
			if pos_s >= 0 and texto.substr(pos_s, len_s) == sim:
				# Si es '&' o '|', evitar partir a la mitad '&&' o '||'
				if len_s == 1 and pos_s > 0 and texto[pos_s - 1] == sim:
					continue
				return {"found": true, "op": sim, "pos": pos_s, "len": len_s}

		for pal in palabras:
			var len_p := pal.length()
			var pos_p := i - len_p + 1
			if pos_p >= 0 and texto.substr(pos_p, len_p).to_lower() == pal:
				var antes_ok := (pos_p == 0) or (texto[pos_p - 1] in [" ", "\t", "(", ")"])
				var despues_idx := pos_p + len_p
				var despues_ok := (despues_idx >= texto.length()) or (texto[despues_idx] in [" ", "\t", "(", ")"])
				if antes_ok and despues_ok:
					return {"found": true, "op": pal, "pos": pos_p, "len": len_p}
	return {"found": false}


func _buscar_comparacion_nivel_cero(texto: String) -> Dictionary:
	var ops := ["==", "!=", "<=", ">=", "<", ">"]
	var prof_par := 0
	var prof_cor := 0
	var comilla := ""
	for i in range(texto.length()):
		var c := texto[i]
		if not comilla.is_empty():
			if c == comilla and (i == 0 or texto[i - 1] != "\\"):
				comilla = ""
			continue
		if c == '"' or c == "'":
			comilla = c
			continue
		if c == "(":
			prof_par += 1
			continue
		if c == ")":
			prof_par -= 1
			continue
		if c == "[":
			prof_cor += 1
			continue
		if c == "]":
			prof_cor -= 1
			continue
		if prof_par != 0 or prof_cor != 0:
			continue

		for op in ops:
			if texto.substr(i, op.length()) == op:
				return {"found": true, "op": op, "pos": i}
	return {"found": false}


func _validar_condicion(cond: String) -> Dictionary:
	var limpia := cond.strip_edges()
	if limpia.is_empty():
		return {"ok": false, "message": "La condición está vacía."}

	if _parentesis_envuelven(limpia):
		return _validar_condicion(limpia.substr(1, limpia.length() - 2))

	var res_or := _buscar_operador_logico_nivel_cero(limpia, ["or"], ["||", "|"])
	if res_or["found"]:
		var izq := _validar_condicion(limpia.substr(0, res_or["pos"]))
		if not izq["ok"]:
			return izq
		return _validar_condicion(limpia.substr(res_or["pos"] + res_or["len"]))

	var res_and := _buscar_operador_logico_nivel_cero(limpia, ["and"], ["&&", "&"])
	if res_and["found"]:
		var izq := _validar_condicion(limpia.substr(0, res_and["pos"]))
		if not izq["ok"]:
			return izq
		return _validar_condicion(limpia.substr(res_and["pos"] + res_and["len"]))

	var limpia_lower := limpia.to_lower()
	if limpia_lower.begins_with("not ") or limpia_lower.begins_with("not("):
		return _validar_condicion(limpia.substr(3))

	var comp := _buscar_comparacion_nivel_cero(limpia)
	if comp["found"]:
		var izq_s := limpia.substr(0, comp["pos"]).strip_edges()
		var der_s := limpia.substr(comp["pos"] + comp["op"].length()).strip_edges()
		if izq_s in SENSORES_SIN_PARENTESIS:
			return {"ok": false, "message": "Te faltaron los paréntesis '()' en la función: usa '" + izq_s + "()'"}
		if _es_expresion_valida(izq_s) and _es_expresion_valida(der_s):
			return {"ok": true}
		return {"ok": false, "message": "Comparación inválida: '" + limpia + "'."}

	if "=" in limpia:
		return {"ok": false, "message": "Usaste '=' en una condición. Para comparar usa '==', '<', '<=', '>', '>=' o '!='."}

	if limpia in SENSORES_SIN_PARENTESIS:
		return {"ok": false, "message": "Te faltaron los paréntesis de la función: usa '" + limpia + "()'"}

	if limpia in ["True", "False", "true", "false"]:
		return {"ok": true}

	if limpia_lower.replace(" ", "") in [
		"spid.hay_mineral()", "hay_mineral()",
		"spid.tiene_espacio()", "tiene_espacio()",
		"spid.en_base()", "en_base()"
	]:
		return {"ok": true}

	if _es_expresion_valida(limpia):
		return {"ok": true}

	return {"ok": false, "message": "Condición no reconocida: '" + limpia + "'."}


func _es_verdadero(val) -> bool:
	if val is bool:
		return val
	if val is int or val is float:
		return val != 0
	if val is String:
		return not val.is_empty()
	if val is Array:
		return not val.is_empty()
	return val != null


func _evaluar_condicion_booleana(
	cond: String,
	evaluar_condicion: Callable,
	variables_env: Dictionary,
	resultado: Dictionary
) -> Dictionary:
	var limpia := cond.strip_edges()
	if _parentesis_envuelven(limpia):
		return await _evaluar_condicion_booleana(limpia.substr(1, limpia.length() - 2), evaluar_condicion, variables_env, resultado)

	var res_or := _buscar_operador_logico_nivel_cero(limpia, ["or"], ["||", "|"])
	if res_or["found"]:
		var izq := await _evaluar_condicion_booleana(limpia.substr(0, res_or["pos"]), evaluar_condicion, variables_env, resultado)
		if not izq.get("ok", false):
			return izq
		if izq["val"]:
			return {"ok": true, "val": true}
		return await _evaluar_condicion_booleana(limpia.substr(res_or["pos"] + res_or["len"]), evaluar_condicion, variables_env, resultado)

	var res_and := _buscar_operador_logico_nivel_cero(limpia, ["and"], ["&&", "&"])
	if res_and["found"]:
		var izq := await _evaluar_condicion_booleana(limpia.substr(0, res_and["pos"]), evaluar_condicion, variables_env, resultado)
		if not izq.get("ok", false):
			return izq
		if not izq["val"]:
			return {"ok": true, "val": false}
		return await _evaluar_condicion_booleana(limpia.substr(res_and["pos"] + res_and["len"]), evaluar_condicion, variables_env, resultado)

	var limpia_lower := limpia.to_lower()
	if limpia_lower.begins_with("not ") or limpia_lower.begins_with("not("):
		var sub := await _evaluar_condicion_booleana(limpia.substr(3), evaluar_condicion, variables_env, resultado)
		if not sub.get("ok", false):
			return sub
		return {"ok": true, "val": not bool(sub["val"])}

	var comp := _buscar_comparacion_nivel_cero(limpia)
	if comp["found"]:
		var op: String = comp["op"]
		var izq_s := limpia.substr(0, comp["pos"]).strip_edges()
		var der_s := limpia.substr(comp["pos"] + op.length()).strip_edges()
		var izq_r := _evaluar_expresion(izq_s, variables_env, resultado, evaluar_condicion)
		if not izq_r.get("ok", false):
			return izq_r
		var der_r := _evaluar_expresion(der_s, variables_env, resultado, evaluar_condicion)
		if not der_r.get("ok", false):
			return der_r
		var a = izq_r["val"]
		var b = der_r["val"]
		var res_comp := false
		match op:
			"==":
				res_comp = str(a) == str(b) if (a is String or b is String) else (a == b)
			"!=":
				res_comp = str(a) != str(b) if (a is String or b is String) else (a != b)
			"<":
				res_comp = int(a) < int(b)
			"<=":
				res_comp = int(a) <= int(b)
			">":
				res_comp = int(a) > int(b)
			">=":
				res_comp = int(a) >= int(b)
		return {"ok": true, "val": res_comp}

	if limpia in ["True", "true"]:
		if evaluar_condicion.is_valid():
			return {"ok": true, "val": bool(await evaluar_condicion.call(limpia))}
		return {"ok": true, "val": true}
	if limpia in ["False", "false"]:
		if evaluar_condicion.is_valid():
			return {"ok": true, "val": bool(await evaluar_condicion.call(limpia))}
		return {"ok": true, "val": false}

	var sin_espacios := limpia_lower.replace(" ", "")
	if sin_espacios in [
		"spid.hay_mineral()", "hay_mineral()",
		"spid.tiene_espacio()", "tiene_espacio()",
		"spid.en_base()", "en_base()"
	]:
		if evaluar_condicion.is_valid():
			return {"ok": true, "val": bool(await evaluar_condicion.call(limpia))}
		return {"ok": true, "val": false}

	var expr_r := _evaluar_expresion(limpia, variables_env, resultado, evaluar_condicion)
	if not expr_r.get("ok", false):
		return expr_r
	return {"ok": true, "val": _es_verdadero(expr_r["val"])}

func detener_ejecucion() -> void:
	if ejecutando:
		detener_solicitado = true
		if esperando_paso:
			_avanzar_paso_solicitado.emit()

func avanzar_un_paso() -> void:
	if ejecutando and esperando_paso:
		_avanzar_paso_solicitado.emit()

func continuar_todo() -> void:
	if ejecutando:
		modo_paso_a_paso = false
		if esperando_paso:
			_avanzar_paso_solicitado.emit()

func _esperar_paso_si_aplica(numero: int, contenido: String) -> void:
	if modo_paso_a_paso and not detener_solicitado:
		esperando_paso = true
		paso_esperando.emit(numero, contenido)
		await _avanzar_paso_solicitado
		esperando_paso = false

func ejecutar_codigo(
	codigo: String,
	ejecutar_comando: Callable,
	evaluar_condicion: Callable = Callable(),
	paso_a_paso: bool = false
) -> Dictionary:
	_tiempo_inicio_msec = Time.get_ticks_msec()
	var resultado := _crear_resultado(codigo)
	var variables_env: Dictionary = {}
	var funciones_env: Dictionary = {}

	if ejecutando:
		resultado["error_type"] = "ejecucion"
		resultado["error_message"] = "Ya existe un programa en ejecución."
		return resultado

	if codigo.length() > MAX_CODE_LENGTH:
		resultado["error_type"] = "limite_codigo"
		resultado["error_message"] = "El programa supera el límite máximo de %d caracteres." % MAX_CODE_LENGTH
		return resultado

	_objective_id_at_start = MissionService.objective_id
	_objective_completed_at_start = (
		MissionService.objective_completed
		or _objective_id_at_start in MissionService.get_completed_missions()
	)
	resultado["objective_id"] = _objective_id_at_start
	resultado["objective_completed"] = false

	ejecutando = true
	detener_solicitado = false
	modo_paso_a_paso = paso_a_paso
	esperando_paso = false
	ejecucion_iniciada.emit(codigo)

	var res_sintaxis: Dictionary = GestorSintaxis.validar_codigo_detallado(codigo) if GestorSintaxis.has_method("validar_codigo_detallado") else {"ok": GestorSintaxis.validar_codigo(codigo)}
	if not res_sintaxis.get("ok", false):
		resultado["error_type"] = "sintaxis_bloqueada"
		resultado["error_message"] = str(res_sintaxis.get("message", "El código utiliza una estructura que todavía no está desbloqueada."))
		resultado["errors"].append({
			"type": resultado["error_type"],
			"line": 0,
			"message": resultado["error_message"]
		})

		error_detectado.emit(resultado["errors"][0])
		_finalizar(resultado)
		return resultado

	var compilacion: Dictionary = compilar_programa(codigo)

	if not compilacion["ok"]:
		var error: Dictionary = compilacion["error"]

		resultado["error_type"] = error["type"]
		resultado["error_message"] = error["message"]
		resultado["errors"].append(error)

		error_detectado.emit(error)
		_finalizar(resultado)
		return resultado

	var instrucciones: Array = compilacion["instrucciones"]
	if "for " in codigo:
		resultado["loop_count"] = 1

		for instruccion in instrucciones:
			resultado["loop_iterations"] = maxi(
				resultado["loop_iterations"],
				int(instruccion.get("loop_iteration", 0))
			)

	var res_bloque := await _ejecutar_bloque(
		instrucciones,
		funciones_env,
		ejecutar_comando,
		evaluar_condicion,
		resultado,
		variables_env,
		0
	)
	if not res_bloque.get("ok", false):
		_finalizar(resultado)
		return resultado

	resultado["success"] = true
	_finalizar(resultado)
	return resultado


func _emitir_error_runtime(num_linea: int, cont_linea: String, mensaje: String, resultado: Dictionary, tipo: String = "ejecucion") -> void:
	var err := {
		"type": tipo,
		"line": num_linea,
		"content": cont_linea,
		"message": mensaje
	}
	resultado["error_type"] = err["type"]
	resultado["error_message"] = err["message"]
	resultado["errors"].append(err)
	error_detectado.emit(err)


func _resolver_rango_for(instruccion: Dictionary, variables_env: Dictionary, resultado: Dictionary, evaluar_condicion: Callable) -> Dictionary:
	var tipo_for: String = str(instruccion.get("tipo_for", "range"))
	var num_linea: int = int(instruccion.get("numero", 0))
	var cont_linea: String = str(instruccion.get("contenido", ""))

	if tipo_for == "lista":
		var elementos: Array = []
		if instruccion.has("list_var") and not str(instruccion["list_var"]).is_empty():
			var l_var: String = str(instruccion["list_var"])
			if not variables_env.has(l_var) or not (variables_env[l_var] is Array):
				return {"ok": false, "message": "La lista '" + l_var + "' no ha sido definida."}
			elementos = variables_env[l_var]
			if resultado.has("variables_used") and l_var not in resultado["variables_used"]:
				resultado["variables_used"].append(l_var)
		else:
			elementos = instruccion.get("list_literal", [])
		return {"ok": true, "valores": elementos}

	if tipo_for == "range":
		var rep: int = int(instruccion.get("repeticiones", 1))
		var r_var: String = str(instruccion.get("range_var", ""))
		if not r_var.is_empty():
			var r_eval := _evaluar_expresion(r_var, variables_env, resultado, evaluar_condicion)
			if not r_eval.get("ok", false):
				return {"ok": false, "message": r_eval.get("message", "Error en range().")}
			rep = int(r_eval["val"])
			var val_rep := _validar_repeticiones_for(rep, cont_linea, num_linea)
			if not val_rep.get("ok", false):
				return {"ok": false, "message": val_rep["error"]["message"]}
		var valores: Array = []
		for i in range(rep):
			valores.append(i)
		return {"ok": true, "valores": valores}

	# range_ext: range(inicio, fin) o range(inicio, fin, paso)
	var args: Array = instruccion.get("range_args", [])
	var vals_args: Array[int] = []
	for a in args:
		var ev := _evaluar_expresion(str(a), variables_env, resultado, evaluar_condicion)
		if not ev.get("ok", false):
			return {"ok": false, "message": ev.get("message", "Error en argumento de range().")}
		vals_args.append(int(ev["val"]))

	var inicio: int = vals_args[0]
	var fin: int = vals_args[1]
	var paso: int = 1 if vals_args.size() < 3 else vals_args[2]
	if paso == 0:
		return {"ok": false, "message": "El paso de range() no puede ser cero."}

	var seq: Array = []
	var actual := inicio
	while (paso > 0 and actual < fin) or (paso < 0 and actual > fin):
		seq.append(actual)
		if seq.size() > MAX_FOR_ITER:
			return {"ok": false, "message": "Por seguridad, el bucle no puede superar %d repeticiones." % MAX_FOR_ITER}
		actual += paso
	return {"ok": true, "valores": seq}


func _ejecutar_bloque(
	instrucciones: Array,
	funciones_env: Dictionary,
	ejecutar_comando: Callable,
	evaluar_condicion: Callable,
	resultado: Dictionary,
	variables_env: Dictionary,
	profundidad: int = 0
) -> Dictionary:
	for instruccion in instrucciones:
		if detener_solicitado:
			break

		var tipo: String = instruccion.get("tipo", "comando")

		if tipo == "def":
			var fn_name: String = instruccion.get("func_name", "")
			var fn_params: Array = instruccion.get("params", [])
			var fn_cuerpo: Array = instruccion.get("cuerpo", [])
			funciones_env[fn_name] = {
				"params": fn_params,
				"cuerpo": fn_cuerpo
			}
			if fn_name not in resultado["functions_defined"]:
				resultado["functions_defined"].append(fn_name)
			if fn_params.size() > 0:
				if not resultado.has("functions_defined_with_params"):
					resultado["functions_defined_with_params"] = []
				if fn_name not in resultado["functions_defined_with_params"]:
					resultado["functions_defined_with_params"].append(fn_name)
			var num_linea_def: int = int(instruccion.get("numero", 0))
			var cont_linea_def: String = str(instruccion.get("contenido", ""))
			linea_iniciada.emit(num_linea_def, cont_linea_def)
			await _esperar_paso_si_aplica(num_linea_def, cont_linea_def)
			linea_finalizada.emit(num_linea_def, cont_linea_def)
			continue

		if tipo == "break":
			var num_b: int = int(instruccion.get("numero", 0))
			var cont_b: String = str(instruccion.get("contenido", "break"))
			linea_iniciada.emit(num_b, cont_b)
			await _esperar_paso_si_aplica(num_b, cont_b)
			linea_finalizada.emit(num_b, cont_b)
			return {"ok": true, "control": "break"}

		if tipo == "continue":
			var num_c: int = int(instruccion.get("numero", 0))
			var cont_c: String = str(instruccion.get("contenido", "continue"))
			linea_iniciada.emit(num_c, cont_c)
			await _esperar_paso_si_aplica(num_c, cont_c)
			linea_finalizada.emit(num_c, cont_c)
			return {"ok": true, "control": "continue"}

		if tipo == "return":
			var num_r: int = int(instruccion.get("numero", 0))
			var cont_r: String = str(instruccion.get("contenido", "return"))
			linea_iniciada.emit(num_r, cont_r)
			await _esperar_paso_si_aplica(num_r, cont_r)
			var ret_val = null
			var ret_expr: String = str(instruccion.get("return_expr", ""))
			if not ret_expr.is_empty():
				var ev_ret := _evaluar_expresion(ret_expr, variables_env, resultado, evaluar_condicion)
				if not ev_ret.get("ok", false):
					_emitir_error_runtime(num_r, cont_r, ev_ret.get("message", "Error en return."), resultado)
					linea_finalizada.emit(num_r, cont_r)
					return {"ok": false}
				ret_val = ev_ret["val"]
			linea_finalizada.emit(num_r, cont_r)
			return {"ok": true, "control": "return", "return_val": ret_val}

		if tipo == "llamada_funcion":
			if instruccion.has("loop_var") and instruccion.has("loop_val"):
				variables_env[instruccion["loop_var"]] = instruccion["loop_val"]
			var res_fn := await _ejecutar_llamada_funcion(
				instruccion,
				funciones_env,
				ejecutar_comando,
				evaluar_condicion,
				resultado,
				variables_env,
				profundidad
			)
			if not res_fn.get("ok", false):
				return {"ok": false}
			continue

		if tipo == "asignacion":
			var num_linea: int = instruccion["numero"]
			var cont_linea: String = instruccion["contenido"]
			linea_iniciada.emit(num_linea, cont_linea)
			await _esperar_paso_si_aplica(num_linea, cont_linea)
			if detener_solicitado:
				linea_finalizada.emit(num_linea, cont_linea)
				break

			var var_name: String = instruccion["var_name"]
			var var_expr: String = instruccion["var_expr"]
			var res_expr := _evaluar_expresion(var_expr, variables_env, resultado, evaluar_condicion)

			if not res_expr.get("ok", false):
				_emitir_error_runtime(num_linea, cont_linea, res_expr.get("message", "Error al evaluar '" + var_expr + "'."), resultado)
				linea_finalizada.emit(num_linea, cont_linea)
				return {"ok": false}

			variables_env[var_name] = res_expr["val"]
			if var_name not in resultado["variables_defined"]:
				resultado["variables_defined"].append(var_name)
			linea_finalizada.emit(num_linea, cont_linea)
			continue

		if tipo == "asignacion_compuesta":
			var num_linea: int = instruccion["numero"]
			var cont_linea: String = instruccion["contenido"]
			linea_iniciada.emit(num_linea, cont_linea)
			await _esperar_paso_si_aplica(num_linea, cont_linea)
			if detener_solicitado:
				linea_finalizada.emit(num_linea, cont_linea)
				break

			var var_name: String = instruccion["var_name"]
			if not variables_env.has(var_name):
				_emitir_error_runtime(num_linea, cont_linea, "La variable '" + var_name + "' no ha sido definida antes de '" + instruccion["op"] + "'.", resultado)
				linea_finalizada.emit(num_linea, cont_linea)
				return {"ok": false}

			var res_expr := _evaluar_expresion(instruccion["var_expr"], variables_env, resultado, evaluar_condicion)
			if not res_expr.get("ok", false):
				_emitir_error_runtime(num_linea, cont_linea, res_expr.get("message", "Error al evaluar expresión."), resultado)
				linea_finalizada.emit(num_linea, cont_linea)
				return {"ok": false}

			var actual: int = int(variables_env[var_name])
			var delta: int = int(res_expr["val"])
			match instruccion["op"]:
				"+=":
					variables_env[var_name] = actual + delta
				"-=":
					variables_env[var_name] = actual - delta
				"*=":
					variables_env[var_name] = actual * delta
				"//=":
					if delta == 0:
						_emitir_error_runtime(num_linea, cont_linea, "División por cero no permitida.", resultado)
						linea_finalizada.emit(num_linea, cont_linea)
						return {"ok": false}
					variables_env[var_name] = floori(float(actual) / float(delta))
				"%=":
					if delta == 0:
						_emitir_error_runtime(num_linea, cont_linea, "Módulo por cero no permitido.", resultado)
						linea_finalizada.emit(num_linea, cont_linea)
						return {"ok": false}
					variables_env[var_name] = actual % delta
			if resultado.has("variables_used") and var_name not in resultado["variables_used"]:
				resultado["variables_used"].append(var_name)
			linea_finalizada.emit(num_linea, cont_linea)
			continue

		if tipo == "asignacion_lista":
			var num_linea: int = instruccion["numero"]
			var cont_linea: String = instruccion["contenido"]
			linea_iniciada.emit(num_linea, cont_linea)
			await _esperar_paso_si_aplica(num_linea, cont_linea)
			var var_name: String = instruccion["var_name"]
			var var_elems: Array = instruccion.get("var_elements", []).duplicate(true)
			variables_env[var_name] = var_elems
			if var_name not in resultado["variables_defined"]:
				resultado["variables_defined"].append(var_name)
			linea_finalizada.emit(num_linea, cont_linea)
			continue

		if tipo == "asignacion_indice":
			var num_linea: int = instruccion["numero"]
			var cont_linea: String = instruccion["contenido"]
			linea_iniciada.emit(num_linea, cont_linea)
			await _esperar_paso_si_aplica(num_linea, cont_linea)
			var var_name: String = instruccion["var_name"]
			if not variables_env.has(var_name) or not (variables_env[var_name] is Array):
				_emitir_error_runtime(num_linea, cont_linea, "'" + var_name + "' no es una lista definida.", resultado)
				linea_finalizada.emit(num_linea, cont_linea)
				return {"ok": false}
			var ev_idx := _evaluar_expresion(instruccion["idx_expr"], variables_env, resultado, evaluar_condicion)
			if not ev_idx.get("ok", false):
				_emitir_error_runtime(num_linea, cont_linea, ev_idx.get("message", "Índice inválido."), resultado)
				linea_finalizada.emit(num_linea, cont_linea)
				return {"ok": false}
			var ev_val := _evaluar_expresion(instruccion["var_expr"], variables_env, resultado, evaluar_condicion)
			if not ev_val.get("ok", false):
				_emitir_error_runtime(num_linea, cont_linea, ev_val.get("message", "Valor inválido."), resultado)
				linea_finalizada.emit(num_linea, cont_linea)
				return {"ok": false}
			var arr: Array = variables_env[var_name]
			var idx: int = int(ev_idx["val"])
			if idx < 0:
				idx = arr.size() + idx
			if idx < 0 or idx >= arr.size():
				_emitir_error_runtime(num_linea, cont_linea, "Índice %d fuera de rango para '%s'." % [int(ev_idx["val"]), var_name], resultado)
				linea_finalizada.emit(num_linea, cont_linea)
				return {"ok": false}
			arr[idx] = ev_val["val"]
			linea_finalizada.emit(num_linea, cont_linea)
			continue

		if tipo == "metodo_lista":
			var num_linea: int = instruccion["numero"]
			var cont_linea: String = instruccion["contenido"]
			linea_iniciada.emit(num_linea, cont_linea)
			await _esperar_paso_si_aplica(num_linea, cont_linea)
			var var_name: String = instruccion["var_name"]
			if not variables_env.has(var_name) or not (variables_env[var_name] is Array):
				_emitir_error_runtime(num_linea, cont_linea, "'" + var_name + "' no es una lista definida.", resultado)
				linea_finalizada.emit(num_linea, cont_linea)
				return {"ok": false}
			var arr_m: Array = variables_env[var_name]
			if resultado.has("variables_used") and var_name not in resultado["variables_used"]:
				resultado["variables_used"].append(var_name)
			if instruccion["metodo"] == "append":
				var ev_a := _evaluar_expresion(instruccion["arg_expr"], variables_env, resultado, evaluar_condicion)
				if not ev_a.get("ok", false):
					_emitir_error_runtime(num_linea, cont_linea, ev_a.get("message", "Error en append()."), resultado)
					linea_finalizada.emit(num_linea, cont_linea)
					return {"ok": false}
				arr_m.append(ev_a["val"])
			elif instruccion["metodo"] == "pop":
				if arr_m.is_empty():
					_emitir_error_runtime(num_linea, cont_linea, "No se puede hacer pop() en una lista vacía.", resultado)
					linea_finalizada.emit(num_linea, cont_linea)
					return {"ok": false}
				if str(instruccion.get("arg_expr", "")).is_empty():
					arr_m.pop_back()
				else:
					var ev_p := _evaluar_expresion(instruccion["arg_expr"], variables_env, resultado, evaluar_condicion)
					if not ev_p.get("ok", false):
						_emitir_error_runtime(num_linea, cont_linea, ev_p.get("message", "Error en pop()."), resultado)
						linea_finalizada.emit(num_linea, cont_linea)
						return {"ok": false}
					var idx_p: int = int(ev_p["val"])
					if idx_p < 0:
						idx_p = arr_m.size() + idx_p
					if idx_p < 0 or idx_p >= arr_m.size():
						_emitir_error_runtime(num_linea, cont_linea, "Índice fuera de rango en pop().", resultado)
						linea_finalizada.emit(num_linea, cont_linea)
						return {"ok": false}
					arr_m.remove_at(idx_p)
			linea_finalizada.emit(num_linea, cont_linea)
			continue

		if tipo == "if":
			if instruccion.has("loop_var") and instruccion.has("loop_val"):
				variables_env[instruccion["loop_var"]] = instruccion["loop_val"]
			var num_linea: int = instruccion["numero"]
			var cont_linea: String = instruccion["contenido"]
			linea_iniciada.emit(num_linea, cont_linea)
			await _esperar_paso_si_aplica(num_linea, cont_linea)
			if detener_solicitado:
				linea_finalizada.emit(num_linea, cont_linea)
				break

			var res_cond := await _evaluar_condicion_booleana(instruccion["condition"], evaluar_condicion, variables_env, resultado)
			if not res_cond.get("ok", false):
				_emitir_error_runtime(num_linea, cont_linea, res_cond.get("message", "Error al evaluar condición."), resultado)
				linea_finalizada.emit(num_linea, cont_linea)
				return {"ok": false}
			var cumple_condicion: bool = bool(res_cond["val"])
			if instruccion.get("inverted", false):
				cumple_condicion = not cumple_condicion

			resultado["if_evaluations"] = resultado.get("if_evaluations", 0) + 1

			var rama_ejecutada := false
			if cumple_condicion:
				rama_ejecutada = true
				resultado["if_branch_taken"] = true
				var cuerpo_if: Array = instruccion.get("cuerpo", [])
				for sub in cuerpo_if:
					if int(instruccion.get("loop_iteration", 0)) > 0:
						sub["loop_iteration"] = instruccion["loop_iteration"]
				var res_if_b := await _ejecutar_bloque(cuerpo_if, funciones_env, ejecutar_comando, evaluar_condicion, resultado, variables_env, profundidad)
				if not res_if_b.get("ok", false):
					return {"ok": false}
				if res_if_b.get("control", "") != "":
					linea_finalizada.emit(num_linea, cont_linea)
					return res_if_b
			else:
				var ramas_elif: Array = instruccion.get("ramas_elif", [])
				for elif_rama in ramas_elif:
					var num_el: int = elif_rama["numero"]
					var cont_el: String = elif_rama["contenido"]
					linea_iniciada.emit(num_el, cont_el)
					await _esperar_paso_si_aplica(num_el, cont_el)
					if detener_solicitado:
						linea_finalizada.emit(num_el, cont_el)
						break
					var res_el := await _evaluar_condicion_booleana(elif_rama["condition"], evaluar_condicion, variables_env, resultado)
					if not res_el.get("ok", false):
						_emitir_error_runtime(num_el, cont_el, res_el.get("message", "Error al evaluar elif."), resultado)
						linea_finalizada.emit(num_el, cont_el)
						return {"ok": false}
					resultado["if_evaluations"] = resultado.get("if_evaluations", 0) + 1
					if bool(res_el["val"]):
						rama_ejecutada = true
						resultado["if_branch_taken"] = true
						var cuerpo_el: Array = elif_rama.get("cuerpo", [])
						for sub in cuerpo_el:
							if int(instruccion.get("loop_iteration", 0)) > 0:
								sub["loop_iteration"] = instruccion["loop_iteration"]
						var res_el_b := await _ejecutar_bloque(cuerpo_el, funciones_env, ejecutar_comando, evaluar_condicion, resultado, variables_env, profundidad)
						linea_finalizada.emit(num_el, cont_el)
						if not res_el_b.get("ok", false):
							return {"ok": false}
						if res_el_b.get("control", "") != "":
							linea_finalizada.emit(num_linea, cont_linea)
							return res_el_b
						break
					linea_finalizada.emit(num_el, cont_el)

			if not rama_ejecutada and instruccion.has("cuerpo_else") and not detener_solicitado:
				resultado["else_branch_taken"] = true
				if instruccion.has("else_numero"):
					linea_iniciada.emit(instruccion["else_numero"], instruccion.get("else_contenido", "else:"))
					await _esperar_paso_si_aplica(instruccion["else_numero"], instruccion.get("else_contenido", "else:"))
					linea_finalizada.emit(instruccion["else_numero"], instruccion.get("else_contenido", "else:"))
				var cuerpo_else: Array = instruccion.get("cuerpo_else", [])
				for sub in cuerpo_else:
					if int(instruccion.get("loop_iteration", 0)) > 0:
						sub["loop_iteration"] = instruccion["loop_iteration"]
				var res_else_b := await _ejecutar_bloque(cuerpo_else, funciones_env, ejecutar_comando, evaluar_condicion, resultado, variables_env, profundidad)
				if not res_else_b.get("ok", false):
					return {"ok": false}
				if res_else_b.get("control", "") != "":
					linea_finalizada.emit(num_linea, cont_linea)
					return res_else_b

			linea_finalizada.emit(num_linea, cont_linea)
			if detener_solicitado:
				break
			continue

		if tipo == "for":
			var num_for: int = instruccion["numero"]
			var cont_for: String = instruccion["contenido"]
			var loop_v: String = str(instruccion.get("loop_var", ""))
			var cuerpo_for: Array = instruccion.get("cuerpo", [])
			var res_rango := _resolver_rango_for(instruccion, variables_env, resultado, evaluar_condicion)
			if not res_rango.get("ok", false):
				_emitir_error_runtime(num_for, cont_for, res_rango.get("message", "Error en bucle for."), resultado)
				return {"ok": false}
			var valores: Array = res_rango["valores"]
			resultado["loop_count"] = maxi(int(resultado.get("loop_count", 0)), 1)

			for it_idx in range(valores.size()):
				if detener_solicitado:
					break
				if not loop_v.is_empty():
					variables_env[loop_v] = valores[it_idx]
				resultado["loop_iterations"] = maxi(int(resultado.get("loop_iterations", 0)), it_idx + 1)
				linea_iniciada.emit(num_for, cont_for)
				await _esperar_paso_si_aplica(num_for, cont_for)
				linea_finalizada.emit(num_for, cont_for)

				var cuerpo_iter: Array = []
				for sub in cuerpo_for:
					var copia_sub: Dictionary = sub.duplicate(true)
					copia_sub["loop_iteration"] = it_idx + 1
					cuerpo_iter.append(copia_sub)

				var res_for_b := await _ejecutar_bloque(cuerpo_iter, funciones_env, ejecutar_comando, evaluar_condicion, resultado, variables_env, profundidad)
				if not res_for_b.get("ok", false):
					return {"ok": false}
				var ctrl_f: String = res_for_b.get("control", "")
				if ctrl_f == "break":
					break
				if ctrl_f == "return":
					return res_for_b
				if ctrl_f == "continue":
					continue
			continue

		if tipo == "while":
			var num_linea: int = instruccion["numero"]
			var cont_linea: String = instruccion["contenido"]
			var condicion: String = instruccion["condition"]
			var invertido: bool = instruccion.get("inverted", false)
			var cuerpo_while: Array = instruccion.get("cuerpo", [])
			const MAX_WHILE_ITER: int = 50
			var iteracion: int = 0
			resultado["loop_count"] = maxi(int(resultado.get("loop_count", 0)), 1)

			while true:
				if detener_solicitado:
					break
				iteracion += 1
				if iteracion > MAX_WHILE_ITER:
					_emitir_error_runtime(
						num_linea,
						cont_linea,
						"Límite de seguridad alcanzado: el bucle while superó 50 iteraciones para prevenir un bucle infinito.",
						resultado
					)
					return {"ok": false}
				linea_iniciada.emit(num_linea, cont_linea)
				await _esperar_paso_si_aplica(num_linea, cont_linea)
				if detener_solicitado:
					linea_finalizada.emit(num_linea, cont_linea)
					break

				var res_w := await _evaluar_condicion_booleana(condicion, evaluar_condicion, variables_env, resultado)
				if not res_w.get("ok", false):
					_emitir_error_runtime(num_linea, cont_linea, res_w.get("message", "Error al evaluar while."), resultado)
					linea_finalizada.emit(num_linea, cont_linea)
					return {"ok": false}
				var cumple: bool = bool(res_w["val"])
				if invertido:
					cumple = not cumple
				linea_finalizada.emit(num_linea, cont_linea)
				if not cumple:
					break

				resultado["loop_iterations"] = maxi(int(resultado.get("loop_iterations", 0)), iteracion)
				var cuerpo_iter_w: Array = []
				for sub in cuerpo_while:
					var copia_w: Dictionary = sub.duplicate(true)
					copia_w["loop_iteration"] = iteracion
					cuerpo_iter_w.append(copia_w)

				var res_wb := await _ejecutar_bloque(cuerpo_iter_w, funciones_env, ejecutar_comando, evaluar_condicion, resultado, variables_env, profundidad)
				if not res_wb.get("ok", false):
					return {"ok": false}
				var ctrl_w: String = res_wb.get("control", "")
				if ctrl_w == "break":
					break
				if ctrl_w == "return":
					return res_wb
				if ctrl_w == "continue":
					continue

			if detener_solicitado:
				break
			progreso_actualizado.emit(resultado)
			continue

		var res_cmd: Dictionary = await _ejecutar_instruccion_simple(
			instruccion,
			ejecutar_comando,
			resultado,
			variables_env
		)
		if not res_cmd.get("ok", false):
			return {"ok": false}

	return {"ok": true}


func _ejecutar_instruccion_simple(
	instruccion: Dictionary,
	ejecutar_comando: Callable,
	resultado: Dictionary,
	variables_env: Dictionary = {}
) -> Dictionary:
	var numero_linea: int = int(instruccion.get("numero", 0))
	var contenido: String = str(instruccion.get("contenido", ""))
	var comando: String = str(instruccion.get("command", instruccion.get("comando", "")))
	var pasos: int = int(instruccion.get("steps", 1))
	var step_var: String = str(instruccion.get("step_var", ""))

	linea_iniciada.emit(numero_linea, contenido)
	await _esperar_paso_si_aplica(numero_linea, contenido)

	if instruccion.has("loop_var") and instruccion.has("loop_val"):
		variables_env[instruccion["loop_var"]] = instruccion["loop_val"]

	if detener_solicitado:
		linea_finalizada.emit(numero_linea, contenido)
		return {
			"ok": false,
			"error_type": "ejecucion",
			"message": "Ejecución detenida."
		}

	if not step_var.is_empty():
		var res_eval := _evaluar_expresion(step_var, variables_env, resultado)
		if res_eval.get("ok", false):
			pasos = int(res_eval["val"])
			if pasos <= 0:
				var error_var := {
					"type": "ejecucion",
					"line": numero_linea,
					"content": contenido,
					"message": "La expresión o variable '" + step_var + "' tiene un valor que debe ser mayor a cero."
				}
				resultado["error_type"] = error_var["type"]
				resultado["error_message"] = error_var["message"]
				resultado["errors"].append(error_var)
				error_detectado.emit(error_var)
				linea_finalizada.emit(numero_linea, contenido)
				return {"ok": false}
		else:
			var error_undef := {
				"type": "sintaxis",
				"line": numero_linea,
				"content": contenido,
				"message": res_eval.get("message", "La variable '" + step_var + "' no ha sido definida antes de su uso.")
			}
			resultado["error_type"] = error_undef["type"]
			resultado["error_message"] = error_undef["message"]
			resultado["errors"].append(error_undef)
			error_detectado.emit(error_undef)
			linea_finalizada.emit(numero_linea, contenido)
			return {"ok": false}

	if comando.is_empty():
		linea_finalizada.emit(numero_linea, contenido)
		return {"ok": true}

	if comando == "mover":
		var dir_objetivo: String = str(instruccion.get("dir_literal", ""))
		var dir_v: String = str(instruccion.get("dir_var", ""))
		if dir_objetivo.is_empty() and not dir_v.is_empty():
			var res_dir := _evaluar_expresion(dir_v, variables_env, resultado)
			if res_dir.get("ok", false):
				dir_objetivo = str(res_dir["val"]).to_lower().replace('"', '').replace("'", "")
			else:
				var err_dir := {
					"type": "ejecucion",
					"line": numero_linea,
					"content": contenido,
					"message": res_dir.get("message", "La variable de dirección '" + dir_v + "' no ha sido definida.")
				}
				resultado["error_type"] = err_dir["type"]
				resultado["error_message"] = err_dir["message"]
				resultado["errors"].append(err_dir)
				error_detectado.emit(err_dir)
				linea_finalizada.emit(numero_linea, contenido)
				return {"ok": false}

		if dir_objetivo not in ["norte", "sur", "este", "oeste"]:
			var err_dir_val := {
				"type": "ejecucion",
				"line": numero_linea,
				"content": contenido,
				"message": "Dirección inválida en spid.mover(): '" + dir_objetivo + "'. Debe ser 'norte', 'sur', 'este' u 'oeste'."
			}
			resultado["error_type"] = err_dir_val["type"]
			resultado["error_message"] = err_dir_val["message"]
			resultado["errors"].append(err_dir_val)
			error_detectado.emit(err_dir_val)
			linea_finalizada.emit(numero_linea, contenido)
			return {"ok": false}

		var res_mov: Dictionary = await ejecutar_comando.call(dir_objetivo, pasos)
		resultado["commands_used"].append("mover")
		resultado["commands_used"].append(dir_objetivo)
		resultado["commands_data"].append({"command": "mover", "direction": dir_objetivo, "steps": pasos})
		resultado["command_count"] += 1
		resultado["movement_count"] += int(res_mov.get("steps_completed", 0))
		var recolectados_m: int = int(res_mov.get("minerals_collected", 0))
		var transferidos_m: int = int(res_mov.get("minerals_transferred", 0))
		resultado["minerals_collected"] += recolectados_m
		resultado["minerals_transferred"] += transferidos_m
		linea_finalizada.emit(numero_linea, contenido)
		return res_mov

	var resultado_comando: Dictionary = await ejecutar_comando.call(
		comando,
		pasos
	)
	resultado["commands_used"].append(comando)
	resultado["commands_data"].append({
		"command": comando,
		"steps": pasos
	})
	resultado["command_count"] += 1
	resultado["movement_count"] += int(resultado_comando.get("steps_completed", 0))
	var recolectados: int = int(resultado_comando.get("minerals_collected", 0))
	var transferidos: int = int(resultado_comando.get("minerals_transferred", 0))
	resultado["minerals_collected"] += recolectados
	resultado["minerals_transferred"] += transferidos
	if (
		_objective_id_at_start == "trabajo_continuo"
		and int(resultado.get("minerals_transferred", 0)) >= 2
	):
		detener_solicitado = true
	elif (
		_objective_id_at_start == "cuota_suministro"
		and int(resultado.get("minerals_transferred", 0)) >= 10
	):
		detener_solicitado = true
	elif (
		_objective_id_at_start in ["ciclo_autonomo", "exploracion_3x3"]
		and int(resultado.get("minerals_transferred", 0)) >= 3
	):
		detener_solicitado = true
	elif (
		_objective_id_at_start in ["variables", "camino_largo"]
		and int(resultado.get("minerals_transferred", 0)) >= 1
	):
		detener_solicitado = true
	if int(instruccion.get("loop_iteration", 0)) > 0:
		resultado["loop_minerals_collected"] += recolectados
	if not resultado_comando.get("ok", false):
		var error_comando := {
			"type": resultado_comando.get("error_type", "ejecucion"),
			"line": numero_linea,
			"content": contenido,
			"message": resultado_comando.get("message", "El comando no pudo completarse.")
		}
		resultado["error_type"] = error_comando["type"]
		resultado["error_message"] = error_comando["message"]
		resultado["errors"].append(error_comando)
		error_detectado.emit(error_comando)
	else:
		MissionService.evaluar_progreso_programa(resultado)
	linea_finalizada.emit(numero_linea, contenido)
	return resultado_comando

func _analizar_asignacion(contenido: String, numero_linea: int) -> Dictionary:
	# 1. Asignación compuesta: +=, -=, *=, //=, %=
	for op_comp in ["//=", "+=", "-=", "*=", "%="]:
		var pos_comp := contenido.find(op_comp)
		if pos_comp != -1:
			var var_c := contenido.substr(0, pos_comp).strip_edges()
			var expr_c := contenido.substr(pos_comp + op_comp.length()).strip_edges()
			if not _es_identificador_valido(var_c):
				return _error_de_linea(numero_linea, contenido, "'" + var_c + "' no es un nombre de variable válido.")
			if not _es_expresion_valida(expr_c):
				return _error_de_linea(numero_linea, contenido, "Expresión inválida en asignación compuesta '" + expr_c + "'.")
			return {
				"ok": true,
				"tipo": "asignacion_compuesta",
				"var_name": var_c,
				"op": op_comp,
				"var_expr": expr_c
			}

	if not ("=" in contenido):
		return {"ok": false}
	if "==" in contenido or ">=" in contenido or "<=" in contenido or "!=" in contenido:
		return {"ok": false}
	var partes := contenido.split("=", false, 1)
	if partes.size() != 2:
		return {"ok": false}
	var nombre_var := partes[0].strip_edges()
	var expr_val := partes[1].strip_edges()

	# 2. Asignación por índice: lista[i] = expr
	var idx_info := _extraer_acceso_indice(nombre_var)
	if idx_info["ok"]:
		if not _es_expresion_valida(idx_info["idx_expr"]):
			return _error_de_linea(numero_linea, contenido, "Índice inválido en asignación de lista.")
		if not _es_expresion_valida(expr_val):
			return _error_de_linea(numero_linea, contenido, "Valor inválido en asignación de lista.")
		return {
			"ok": true,
			"tipo": "asignacion_indice",
			"var_name": idx_info["nombre"],
			"idx_expr": idx_info["idx_expr"],
			"var_expr": expr_val
		}

	if not _es_identificador_valido(nombre_var):
		if nombre_var in PALABRAS_RESERVADAS:
			return _error_de_linea(
				numero_linea,
				contenido,
				"No puedes usar '" + nombre_var + "' como nombre de variable porque es una palabra reservada."
			)
		return _error_de_linea(
			numero_linea,
			contenido,
			"'" + nombre_var + "' no es un nombre de variable válido."
		)

	if _es_lista_valida(expr_val):
		var elementos := _parsear_elementos_lista(expr_val)
		return {
			"ok": true,
			"tipo": "asignacion_lista",
			"var_name": nombre_var,
			"var_elements": elementos,
			"var_expr": expr_val
		}

	if not _es_expresion_valida(expr_val):
		return _error_de_linea(
			numero_linea,
			contenido,
			"El valor asignado a '" + nombre_var + "' debe ser un número entero, una lista, una variable o una expresión válida."
		)

	return {
		"ok": true,
		"tipo": "asignacion",
		"var_name": nombre_var,
		"var_expr": expr_val
	}


func _analizar_metodo_lista(contenido: String, numero_linea: int) -> Dictionary:
	var regex := RegEx.new()
	if regex.compile("^([A-Za-z_][A-Za-z0-9_]*)\\.(append|pop)\\((.*)\\)$") != OK:
		return {"es_metodo": false}
	var m := regex.search(contenido)
	if m == null:
		return {"es_metodo": false}
	var nombre_var := m.get_string(1).strip_edges()
	var metodo := m.get_string(2).strip_edges()
	var arg := m.get_string(3).strip_edges()
	if nombre_var == "spid" or not _es_identificador_valido(nombre_var):
		return {"es_metodo": false}
	if metodo == "append":
		if arg.is_empty() or not _es_expresion_valida(arg):
			return {"es_metodo": true, "ok": false, "error": _error_de_linea(numero_linea, contenido, "append() requiere una expresión válida.")}
		return {"es_metodo": true, "ok": true, "tipo": "metodo_lista", "var_name": nombre_var, "metodo": "append", "arg_expr": arg}
	if metodo == "pop":
		if not arg.is_empty() and not _es_expresion_valida(arg):
			return {"es_metodo": true, "ok": false, "error": _error_de_linea(numero_linea, contenido, "El índice de pop() debe ser una expresión válida.")}
		return {"es_metodo": true, "ok": true, "tipo": "metodo_lista", "var_name": nombre_var, "metodo": "pop", "arg_expr": arg}
	return {"es_metodo": false}

func analizar_linea(contenido: String, numero_linea: int) -> Dictionary:
	if not contenido.begins_with("spid."):
		return _error_de_linea(
			numero_linea,
			contenido,
			"La instrucción debe comenzar con 'spid.' o ser una asignación de variable (ej: pasos = 2)."
		)

	var posicion_punto := contenido.find(".")
	var posicion_parentesis_izquierdo := contenido.find("(")
	var posicion_parentesis_derecho := contenido.rfind(")")

	if posicion_parentesis_izquierdo == -1:
		return _error_de_linea(
			numero_linea,
			contenido,
			"Falta el paréntesis de apertura."
		)

	if posicion_parentesis_derecho == -1:
		return _error_de_linea(
			numero_linea,
			contenido,
			"Falta el paréntesis de cierre."
		)

	if posicion_parentesis_derecho != contenido.length() - 1:
		return _error_de_linea(
			numero_linea,
			contenido,
			"Hay contenido después del paréntesis de cierre."
		)

	var comando := contenido.substr(
		posicion_punto + 1,
		posicion_parentesis_izquierdo - posicion_punto - 1
	).strip_edges()

	var comandos_validos := [
		"norte",
		"sur",
		"este",
		"oeste",
		"minar",
		"transferir",
		"mover"
	]

	if comando not in comandos_validos:
		return _error_de_linea(
			numero_linea,
			contenido,
			"spid no conoce el comando '" + comando + "'."
		)

	var argumento := contenido.substr(
		posicion_parentesis_izquierdo + 1,
		posicion_parentesis_derecho - posicion_parentesis_izquierdo - 1
	).strip_edges()

	if comando == "mover":
		if argumento.is_empty():
			return _error_de_linea(
				numero_linea,
				contenido,
				"spid.mover() requiere especificar la dirección (ej: spid.mover('norte') o spid.mover(direccion))."
			)
		var partes_mover := _dividir_por_comas_nivel_cero(argumento)
		var dir_arg := partes_mover[0].strip_edges()
		var pasos_mover := 1
		var step_var_mover := ""
		if partes_mover.size() > 1:
			var p_arg := partes_mover[1].strip_edges()
			if p_arg.is_valid_int():
				pasos_mover = int(p_arg)
			elif _es_expresion_valida(p_arg):
				step_var_mover = p_arg
		var dir_literal := ""
		var dir_var := ""
		if (dir_arg.begins_with('"') and dir_arg.ends_with('"')) or (dir_arg.begins_with("'") and dir_arg.ends_with("'")):
			dir_literal = dir_arg.substr(1, dir_arg.length() - 2).to_lower()
		elif _es_identificador_valido(dir_arg) or _es_expresion_valida(dir_arg):
			dir_var = dir_arg
		else:
			return _error_de_linea(
				numero_linea,
				contenido,
				"El parámetro de dirección en spid.mover() debe ser un texto entre comillas o una variable/expresión válida."
			)
		return {
			"ok": true,
			"command": "mover",
			"steps": pasos_mover,
			"step_var": step_var_mover,
			"dir_literal": dir_literal,
			"dir_var": dir_var
		}

	var pasos := 1
	var step_var := ""

	if not argumento.is_empty():
		if argumento.is_valid_int():
			pasos = int(argumento)
			if pasos <= 0:
				return _error_de_linea(
					numero_linea,
					contenido,
					"La cantidad de pasos debe ser mayor que cero."
				)
		elif _es_identificador_valido(argumento) or _es_expresion_valida(argumento):
			step_var = argumento
		else:
			return _error_de_linea(
				numero_linea,
				contenido,
				"El parámetro debe ser un número entero, una variable o una expresión válida (ej. 'limite - 1')."
			)

	if comando in ["minar", "transferir"] and not argumento.is_empty():
		return _error_de_linea(
			numero_linea,
			contenido,
			"El comando '" + comando + "' no recibe parámetros."
		)

	return {
		"ok": true,
		"command": comando,
		"steps": pasos,
		"step_var": step_var
	}

func _crear_instruccion_comando(numero_linea: int, contenido: String, analisis: Dictionary) -> Dictionary:
	return {
		"tipo": "comando",
		"numero": numero_linea,
		"contenido": contenido,
		"command": analisis["command"],
		"steps": analisis.get("steps", 1),
		"step_var": analisis.get("step_var", ""),
		"dir_literal": analisis.get("dir_literal", ""),
		"dir_var": analisis.get("dir_var", "")
	}

func _analizar_def(contenido: String, numero_linea: int) -> Dictionary:
	var regex := RegEx.new()
	if regex.compile("^(?i)def\\s+([A-Za-z_][A-Za-z0-9_]*)\\s*\\(([^)]*)\\)\\s*:$") != OK:
		return _error_de_linea(numero_linea, contenido, "Error en el analizador de funciones.")
	var coincidencia := regex.search(contenido)
	if coincidencia == null:
		return _error_de_linea(numero_linea, contenido, "Sintaxis de función incorrecta. Usa: def nombre(parametros):")
	var func_name := coincidencia.get_string(1).strip_edges()
	if not _es_identificador_valido(func_name):
		return _error_de_linea(numero_linea, contenido, "'" + func_name + "' no es un nombre de función válido.")
	var raw_params := coincidencia.get_string(2).strip_edges()
	var params: Array = []
	if not raw_params.is_empty():
		var partes := raw_params.split(",")
		for p in partes:
			var p_name := p.strip_edges()
			if p_name.is_empty() or not _es_identificador_valido(p_name):
				return _error_de_linea(numero_linea, contenido, "'" + p_name + "' no es un nombre de parámetro válido.")
			if p_name in PALABRAS_RESERVADAS:
				return _error_de_linea(numero_linea, contenido, "No puedes usar la palabra reservada '" + p_name + "' como parámetro.")
			if p_name in params:
				return _error_de_linea(numero_linea, contenido, "El parámetro '" + p_name + "' está duplicado.")
			params.append(p_name)
	return {
		"ok": true,
		"func_name": func_name,
		"params": params
	}

func _analizar_llamada_funcion(contenido: String, funciones_conocidas: Dictionary, numero_linea: int) -> Dictionary:
	var regex := RegEx.new()
	if regex.compile("^(?i)([A-Za-z_][A-Za-z0-9_]*)\\s*\\((.*)\\)$") != OK:
		return {"es_llamada": false}
	var coincidencia := regex.search(contenido.strip_edges())
	if coincidencia == null:
		return {"es_llamada": false}
	var fn_name := coincidencia.get_string(1).strip_edges()
	if fn_name.begins_with("spid.") or fn_name == "spid" or fn_name in ["range", "len", "print", "while", "for", "if", "def"]:
		return {"es_llamada": false}
	if not funciones_conocidas.has(fn_name):
		return {
			"es_llamada": true,
			"ok": false,
			"type": "sintaxis",
			"line": numero_linea,
			"content": contenido,
			"message": "La función '" + fn_name + "()' no ha sido definida antes de su uso."
		}

	var raw_args := coincidencia.get_string(2).strip_edges()
	var args: Array = []
	if not raw_args.is_empty():
		var current := ""
		var in_single := false
		var in_double := false
		for i in range(raw_args.length()):
			var c := raw_args[i]
			if c == "'" and not in_double:
				in_single = not in_single
				current += c
			elif c == '"' and not in_single:
				in_double = not in_double
				current += c
			elif c == ',' and not in_single and not in_double:
				var arg_clean := current.strip_edges()
				if arg_clean.is_empty():
					return {
						"es_llamada": true,
						"ok": false,
						"type": "sintaxis",
						"line": numero_linea,
						"content": contenido,
						"message": "Argumento vacío en la llamada a '" + fn_name + "'."
					}
				args.append(arg_clean)
				current = ""
			else:
				current += c
		var last_arg := current.strip_edges()
		if last_arg.is_empty():
			return {
				"es_llamada": true,
				"ok": false,
				"type": "sintaxis",
				"line": numero_linea,
				"content": contenido,
				"message": "Argumento vacío o coma sobrante en la llamada a '" + fn_name + "'."
			}
		args.append(last_arg)

	var fn_data = funciones_conocidas[fn_name]
	var expected_params: Array = []
	if fn_data is Dictionary:
		expected_params = fn_data.get("params", [])

	if args.size() != expected_params.size():
		return {
			"es_llamada": true,
			"ok": false,
			"type": "sintaxis",
			"line": numero_linea,
			"content": contenido,
			"message": "La función '" + fn_name + "' espera " + str(expected_params.size()) + " parámetro(s), pero recibió " + str(args.size()) + "."
		}

	return {
		"es_llamada": true,
		"ok": true,
		"tipo": "llamada_funcion",
		"func_name": fn_name,
		"args": args,
		"numero": numero_linea,
		"contenido": contenido
	}

func _ejecutar_llamada_funcion(
	instruccion: Dictionary,
	funciones_env: Dictionary,
	ejecutar_comando: Callable,
	evaluar_condicion: Callable,
	resultado: Dictionary,
	variables_env: Dictionary,
	profundidad: int = 0
) -> Dictionary:
	if profundidad > 10:
		var err_rec := {
			"type": "ejecucion",
			"line": int(instruccion.get("numero", 0)),
			"content": str(instruccion.get("contenido", "")),
			"message": "Límite de recursión alcanzado al invocar funciones."
		}
		resultado["error_type"] = err_rec["type"]
		resultado["error_message"] = err_rec["message"]
		resultado["errors"].append(err_rec)
		error_detectado.emit(err_rec)
		return {"ok": false}

	var fn_name: String = instruccion.get("func_name", "")
	var num_linea: int = int(instruccion.get("numero", 0))
	var cont_linea: String = str(instruccion.get("contenido", ""))
	var args_exprs: Array = instruccion.get("args", [])

	linea_iniciada.emit(num_linea, cont_linea)
	await _esperar_paso_si_aplica(num_linea, cont_linea)

	if not resultado.has("functions_called"):
		resultado["functions_called"] = []
	if fn_name not in resultado["functions_called"]:
		resultado["functions_called"].append(fn_name)

	if not args_exprs.is_empty():
		if not resultado.has("functions_called_with_args"):
			resultado["functions_called_with_args"] = []
		if fn_name not in resultado["functions_called_with_args"]:
			resultado["functions_called_with_args"].append(fn_name)

	if not funciones_env.has(fn_name):
		var err := {
			"type": "ejecucion",
			"line": num_linea,
			"content": cont_linea,
			"message": "La función '" + fn_name + "' no está definida."
		}
		resultado["error_type"] = err["type"]
		resultado["error_message"] = err["message"]
		resultado["errors"].append(err)
		error_detectado.emit(err)
		linea_finalizada.emit(num_linea, cont_linea)
		return {"ok": false}

	var fn_data = funciones_env[fn_name]
	var cuerpo: Array = []
	var params: Array = []
	if fn_data is Dictionary:
		cuerpo = fn_data.get("cuerpo", [])
		params = fn_data.get("params", [])
	elif fn_data is Array:
		cuerpo = fn_data

	var backup_params: Dictionary = {}
	if not params.is_empty():
		for i in range(params.size()):
			var p_name: String = params[i]
			var arg_expr: String = args_exprs[i]
			var res_arg := _evaluar_expresion(arg_expr, variables_env, resultado)
			if not res_arg.get("ok", false):
				var err_arg := {
					"type": "ejecucion",
					"line": num_linea,
					"content": cont_linea,
					"message": "Error al evaluar argumento '" + arg_expr + "': " + res_arg.get("message", "Expresión inválida.")
				}
				resultado["error_type"] = err_arg["type"]
				resultado["error_message"] = err_arg["message"]
				resultado["errors"].append(err_arg)
				error_detectado.emit(err_arg)
				linea_finalizada.emit(num_linea, cont_linea)
				return {"ok": false}
			if variables_env.has(p_name):
				backup_params[p_name] = variables_env[p_name]
			variables_env[p_name] = res_arg["val"]

	var res_bloque := await _ejecutar_bloque(
		cuerpo, funciones_env, ejecutar_comando, evaluar_condicion, resultado, variables_env, profundidad + 1
	)
	var ok_status: bool = res_bloque.get("ok", false)

	for p_name in params:
		if backup_params.has(p_name):
			variables_env[p_name] = backup_params[p_name]
		else:
			variables_env.erase(p_name)

	linea_finalizada.emit(num_linea, cont_linea)
	return {"ok": ok_status}

func _contar_espacios_sangria(linea: String) -> int:
	var espacios := 0
	for i in range(linea.length()):
		var c := linea[i]
		if c == "\t":
			espacios += 4
		elif c == " ":
			espacios += 1
		else:
			break
	return espacios

func _bloque_contiene_control_flujo(cuerpo: Array) -> bool:
	for ins in cuerpo:
		var t: String = ins.get("tipo", "")
		if t in ["break", "continue", "return"]:
			return true
		if ins.has("cuerpo") and _bloque_contiene_control_flujo(ins["cuerpo"]):
			return true
		if ins.has("cuerpo_else") and _bloque_contiene_control_flujo(ins["cuerpo_else"]):
			return true
		if ins.has("ramas_elif"):
			for el in ins["ramas_elif"]:
				if _bloque_contiene_control_flujo(el.get("cuerpo", [])):
					return true
	return false


func compilar_programa(codigo: String) -> Dictionary:
	var lineas := codigo.split("\n")
	var variables_compile_env: Dictionary = {}
	var funciones_compile_env: Dictionary = {}
	var res := _compilar_bloque(
		lineas, 0, -1, variables_compile_env, funciones_compile_env, true, false, false
	)
	if not res.get("ok", false):
		return res
	return {
		"ok": true,
		"instrucciones": res["instrucciones"]
	}


func _compilar_bloque(
	lineas: Array,
	indice_inicio: int,
	sangria_padre: int,
	variables_compile_env: Dictionary,
	funciones_compile_env: Dictionary,
	es_nivel_raiz: bool,
	en_bucle: bool,
	en_funcion: bool
) -> Dictionary:
	var instrucciones: Array = []
	var indice := indice_inicio
	var sangria_bloque := -1

	while indice < lineas.size():
		var linea_original: String = lineas[indice]
		var contenido := linea_original.strip_edges()
		var numero_linea := indice + 1

		if contenido.is_empty() or contenido.begins_with("#"):
			indice += 1
			continue

		var sangria_actual := _contar_espacios_sangria(linea_original)
		if sangria_padre >= 0:
			if sangria_actual <= sangria_padre:
				break
			if sangria_bloque == -1:
				sangria_bloque = sangria_actual
			elif sangria_actual < sangria_bloque:
				break

		var contenido_lower := contenido.to_lower()

		if contenido_lower == "break":
			if not en_bucle:
				return _error_de_linea(numero_linea, contenido, "'break' solo puede usarse dentro de un bucle for o while.")
			instrucciones.append({"tipo": "break", "numero": numero_linea, "contenido": contenido, "loop_iteration": 0})
			indice += 1
			continue

		if contenido_lower == "continue":
			if not en_bucle:
				return _error_de_linea(numero_linea, contenido, "'continue' solo puede usarse dentro de un bucle for o while.")
			instrucciones.append({"tipo": "continue", "numero": numero_linea, "contenido": contenido, "loop_iteration": 0})
			indice += 1
			continue

		if contenido_lower == "return" or contenido_lower.begins_with("return "):
			if not en_funcion:
				return _error_de_linea(numero_linea, contenido, "'return' solo puede usarse dentro de una función def.")
			var ret_expr := ""
			if contenido.length() > 6:
				ret_expr = contenido.substr(6).strip_edges()
				if not ret_expr.is_empty() and not _es_expresion_valida(ret_expr):
					return _error_de_linea(numero_linea, contenido, "Expresión inválida en return: '" + ret_expr + "'.")
			instrucciones.append({"tipo": "return", "numero": numero_linea, "contenido": contenido, "return_expr": ret_expr, "loop_iteration": 0})
			indice += 1
			continue

		if contenido_lower.begins_with("def "):
			var resultado_def: Dictionary = _analizar_def(contenido, numero_linea)
			if not resultado_def["ok"]:
				return resultado_def

			var func_name: String = resultado_def["func_name"]
			if func_name in PALABRAS_RESERVADAS:
				return _error_de_linea(
					numero_linea,
					contenido,
					"No puedes usar '" + func_name + "' como nombre de función porque es una palabra reservada."
				)

			var def_params: Array = resultado_def.get("params", [])
			var env_fn := variables_compile_env.duplicate()
			for p in def_params:
				env_fn[p] = 1
			var res_fn_bloque := _compilar_bloque(
				lineas, indice + 1, sangria_actual, env_fn, funciones_compile_env, false, false, true
			)
			if not res_fn_bloque.get("ok", false):
				return res_fn_bloque

			var cuerpo_func: Array = res_fn_bloque["instrucciones"]
			indice = int(res_fn_bloque["siguiente_indice"])

			if cuerpo_func.is_empty():
				return _error_de_linea(
					numero_linea,
					contenido,
					"La función 'def " + func_name + "()' necesita al menos una instrucción con sangría."
				)

			funciones_compile_env[func_name] = {
				"params": def_params,
				"cuerpo": cuerpo_func
			}
			instrucciones.append({
				"tipo": "def",
				"numero": numero_linea,
				"contenido": contenido,
				"func_name": func_name,
				"params": def_params,
				"cuerpo": cuerpo_func,
				"loop_iteration": 0
			})
			continue

		var res_met := _analizar_metodo_lista(contenido, numero_linea)
		if res_met.get("es_metodo", false):
			if not res_met.get("ok", false):
				return res_met["error"]
			res_met["numero"] = numero_linea
			res_met["contenido"] = contenido
			res_met["loop_iteration"] = 0
			instrucciones.append(res_met)
			indice += 1
			continue

		var res_asig := _analizar_asignacion(contenido, numero_linea)
		if res_asig.get("tipo", "") in ["asignacion", "asignacion_compuesta", "asignacion_indice"]:
			if not res_asig["ok"]:
				return res_asig
			if res_asig["tipo"] == "asignacion":
				var vname: String = res_asig["var_name"]
				var vexpr: String = res_asig["var_expr"]
				var res_compile_expr := _evaluar_expresion(vexpr, variables_compile_env, {})
				if res_compile_expr.get("ok", false):
					variables_compile_env[vname] = res_compile_expr["val"]
			res_asig["numero"] = numero_linea
			res_asig["contenido"] = contenido
			res_asig["loop_iteration"] = 0
			instrucciones.append(res_asig)
			indice += 1
			continue

		if res_asig.get("tipo", "") == "asignacion_lista":
			if not res_asig["ok"]:
				return res_asig
			var vname_l: String = res_asig["var_name"]
			var velements: Array = res_asig["var_elements"]
			variables_compile_env[vname_l] = velements
			instrucciones.append({
				"tipo": "asignacion_lista",
				"numero": numero_linea,
				"contenido": contenido,
				"var_name": vname_l,
				"var_elements": velements,
				"loop_iteration": 0
			})
			indice += 1
			continue

		if contenido_lower.begins_with("if "):
			var resultado_if: Dictionary = _analizar_if(contenido, numero_linea)
			if not resultado_if["ok"]:
				return resultado_if

			var res_if_b := _compilar_bloque(
				lineas, indice + 1, sangria_actual, variables_compile_env, funciones_compile_env, false, en_bucle, en_funcion
			)
			if not res_if_b.get("ok", false):
				return res_if_b

			var cuerpo_if: Array = res_if_b["instrucciones"]
			indice = int(res_if_b["siguiente_indice"])

			if cuerpo_if.is_empty():
				return _error_de_linea(
					numero_linea,
					contenido,
					"El condicional if necesita al menos una instrucción con sangría."
				)

			var ramas_elif: Array = []
			var cuerpo_else: Array = []
			var else_numero: int = 0
			var else_contenido: String = ""

			while indice < lineas.size():
				var idx_la := indice
				while idx_la < lineas.size():
					var l_la: String = lineas[idx_la]
					if l_la.strip_edges().is_empty() or l_la.strip_edges().begins_with("#"):
						idx_la += 1
						continue
					break
				if idx_la >= lineas.size():
					break

				var linea_next: String = lineas[idx_la]
				var sangria_next := _contar_espacios_sangria(linea_next)
				var cont_next: String = linea_next.strip_edges()
				var cont_next_lower: String = cont_next.to_lower()

				if cont_next_lower.begins_with("elif ") or cont_next_lower == "elif:":
					if sangria_next != sangria_actual:
						return _error_de_linea(idx_la + 1, cont_next, "La sangría de 'elif' debe coincidir con el 'if' correspondiente.")
					var res_elif := _analizar_elif(cont_next, idx_la + 1)
					if not res_elif["ok"]:
						return res_elif
					var res_el_b := _compilar_bloque(
						lineas, idx_la + 1, sangria_actual, variables_compile_env, funciones_compile_env, false, en_bucle, en_funcion
					)
					if not res_el_b.get("ok", false):
						return res_el_b
					var cuerpo_el: Array = res_el_b["instrucciones"]
					if cuerpo_el.is_empty():
						return _error_de_linea(idx_la + 1, cont_next, "El bloque elif necesita al menos una instrucción con sangría.")
					ramas_elif.append({
						"numero": idx_la + 1,
						"contenido": cont_next,
						"condition": res_elif["condition"],
						"cuerpo": cuerpo_el
					})
					indice = int(res_el_b["siguiente_indice"])
					continue

				if cont_next_lower.begins_with("else"):
					if sangria_next != sangria_actual:
						return _error_de_linea(idx_la + 1, cont_next, "La sangría de 'else:' debe coincidir con el 'if' correspondiente.")
					if cont_next_lower != "else:":
						return _error_de_linea(idx_la + 1, cont_next, "Sintaxis incorrecta. Usa 'else:' con dos puntos al final.")
					else_numero = idx_la + 1
					else_contenido = cont_next
					var res_else_b := _compilar_bloque(
						lineas, idx_la + 1, sangria_actual, variables_compile_env, funciones_compile_env, false, en_bucle, en_funcion
					)
					if not res_else_b.get("ok", false):
						return res_else_b
					cuerpo_else = res_else_b["instrucciones"]
					indice = int(res_else_b["siguiente_indice"])
					if cuerpo_else.is_empty():
						return _error_de_linea(else_numero, else_contenido, "El bloque else necesita al menos una instrucción con sangría.")
					break
				break

			var ins_if: Dictionary = {
				"tipo": "if",
				"numero": numero_linea,
				"contenido": contenido,
				"condition": resultado_if["condition"],
				"inverted": resultado_if["inverted"],
				"cuerpo": cuerpo_if,
				"loop_iteration": 0
			}
			if not ramas_elif.is_empty():
				ins_if["ramas_elif"] = ramas_elif
			if not cuerpo_else.is_empty():
				ins_if["cuerpo_else"] = cuerpo_else
				ins_if["else_numero"] = else_numero
				ins_if["else_contenido"] = else_contenido

			instrucciones.append(ins_if)
			continue

		if contenido_lower.begins_with("elif ") or contenido_lower == "elif:":
			return _error_de_linea(numero_linea, contenido, "La instrucción 'elif' no tiene un 'if' previo correspondiente.")

		if contenido_lower.begins_with("else"):
			return _error_de_linea(numero_linea, contenido, "La instrucción 'else:' no tiene un 'if' previo correspondiente.")

		if contenido_lower.begins_with("for "):
			var resultado_for: Dictionary = _analizar_for(contenido, numero_linea)
			if not resultado_for["ok"]:
				return resultado_for

			var range_var: String = str(resultado_for.get("range_var", ""))
			var repeticiones: int = int(resultado_for.get("repeticiones", 0))
			var loop_v: String = str(resultado_for.get("loop_var", ""))

			if resultado_for.get("tipo_for") == "lista":
				if resultado_for.has("list_var"):
					var l_var: String = resultado_for["list_var"]
					if not variables_compile_env.has(l_var):
						return _error_de_linea(numero_linea, contenido, "La lista '" + l_var + "' no ha sido definida antes de su uso.")
			elif resultado_for.get("tipo_for") == "range" and not range_var.is_empty():
				var res_range := _evaluar_expresion(range_var, variables_compile_env, {})
				if res_range.get("ok", false):
					repeticiones = int(res_range["val"])
				else:
					return _error_de_linea(numero_linea, contenido, "La variable '" + range_var + "' no ha sido definida antes de su uso en range().")
				var validacion := _validar_repeticiones_for(repeticiones, contenido, numero_linea)
				if not validacion["ok"]:
					return validacion

			var env_for := variables_compile_env.duplicate()
			if not loop_v.is_empty():
				env_for[loop_v] = 0
			var res_for_b := _compilar_bloque(
				lineas, indice + 1, sangria_actual, env_for, funciones_compile_env, false, true, en_funcion
			)
			if not res_for_b.get("ok", false):
				return res_for_b

			var cuerpo_for: Array = res_for_b["instrucciones"]
			indice = int(res_for_b["siguiente_indice"])

			if cuerpo_for.is_empty():
				return _error_de_linea(numero_linea, contenido, "El bucle necesita al menos una instrucción con sangría.")

			var puede_expandir_raiz: bool = (
				es_nivel_raiz
				and str(resultado_for.get("tipo_for", "")) in ["range", "lista"]
				and not _bloque_contiene_control_flujo(cuerpo_for)
			)

			if puede_expandir_raiz:
				if resultado_for.get("tipo_for") == "lista":
					var lista_elem: Array = []
					if resultado_for.has("list_var"):
						var lv: String = resultado_for["list_var"]
						if variables_compile_env.has(lv) and variables_compile_env[lv] is Array:
							lista_elem = variables_compile_env[lv]
					else:
						lista_elem = resultado_for.get("list_literal", [])
					for it_idx in range(lista_elem.size()):
						var item_val = lista_elem[it_idx]
						for ins in cuerpo_for:
							var copia: Dictionary = ins.duplicate(true)
							copia["loop_iteration"] = it_idx + 1
							copia["loop_var"] = loop_v
							copia["loop_val"] = item_val
							instrucciones.append(copia)
				else:
					for iteracion in range(repeticiones):
						for ins in cuerpo_for:
							var copia: Dictionary = ins.duplicate(true)
							copia["loop_iteration"] = iteracion + 1
							if not loop_v.is_empty():
								copia["loop_var"] = loop_v
								copia["loop_val"] = iteracion
							instrucciones.append(copia)
			else:
				var ins_for: Dictionary = resultado_for.duplicate(true)
				ins_for["tipo"] = "for"
				ins_for["numero"] = numero_linea
				ins_for["contenido"] = contenido
				ins_for["cuerpo"] = cuerpo_for
				ins_for["loop_iteration"] = 0
				instrucciones.append(ins_for)
			continue

		if contenido_lower.begins_with("while "):
			var resultado_while: Dictionary = _analizar_while(contenido, numero_linea)
			if not resultado_while["ok"]:
				return resultado_while

			var res_w_b := _compilar_bloque(
				lineas, indice + 1, sangria_actual, variables_compile_env, funciones_compile_env, false, true, en_funcion
			)
			if not res_w_b.get("ok", false):
				return res_w_b

			var cuerpo_while: Array = res_w_b["instrucciones"]
			indice = int(res_w_b["siguiente_indice"])

			if cuerpo_while.is_empty():
				return _error_de_linea(numero_linea, contenido, "El bucle while necesita al menos una instrucción con sangría.")

			instrucciones.append({
				"tipo": "while",
				"numero": numero_linea,
				"contenido": contenido,
				"condition": resultado_while["condition"],
				"inverted": resultado_while["inverted"],
				"cuerpo": cuerpo_while,
				"loop_iteration": 0
			})
			continue

		var llamada_raiz := _analizar_llamada_funcion(contenido, funciones_compile_env, numero_linea)
		if llamada_raiz.get("es_llamada", false):
			if not llamada_raiz["ok"]:
				return llamada_raiz
			instrucciones.append(llamada_raiz)
			indice += 1
			continue

		var analisis: Dictionary = analizar_linea(contenido, numero_linea)
		if not analisis["ok"]:
			return analisis

		var ins_raiz := _crear_instruccion_comando(numero_linea, contenido, analisis)
		ins_raiz["loop_iteration"] = 0
		instrucciones.append(ins_raiz)
		indice += 1

	return {
		"ok": true,
		"instrucciones": instrucciones,
		"siguiente_indice": indice
	}


func _analizar_for(
	contenido: String,
	numero_linea: int
) -> Dictionary:
	var expresion_range := RegEx.new()
	var patron_range := "^(?i)for\\s+([A-Za-z_][A-Za-z0-9_]*)\\s+in\\s+range\\((.+)\\):$"

	if expresion_range.compile(patron_range) != OK:
		return _error_de_linea(
			numero_linea,
			contenido,
			"No se pudo preparar el analizador del bucle."
		)

	var coincidencia_range := expresion_range.search(contenido)

	if coincidencia_range != null:
		var loop_var := coincidencia_range.get_string(1).strip_edges()
		if not _es_identificador_valido(loop_var):
			return _error_de_linea(
				numero_linea,
				contenido,
				"'" + loop_var + "' no es un nombre de variable válido para el bucle for."
			)
		var arg_raw := coincidencia_range.get_string(2).strip_edges()
		var args_range := _dividir_por_comas_nivel_cero(arg_raw)

		if args_range.size() == 1:
			var arg_range := args_range[0]
			var repeticiones := 0
			var range_var := ""

			if arg_range.is_valid_int():
				repeticiones = int(arg_range)
			elif _es_identificador_valido(arg_range) or _es_expresion_valida(arg_range):
				range_var = arg_range
			else:
				return _error_de_linea(
					numero_linea,
					contenido,
					"range() debe contener un número entero o una variable válida."
				)

			if not range_var.is_empty():
				return {
					"ok": true,
					"tipo_for": "range",
					"loop_var": loop_var,
					"repeticiones": 1,
					"range_var": range_var,
					"range_args": args_range
				}

			var res_val := _validar_repeticiones_for(repeticiones, contenido, numero_linea)
			if res_val["ok"]:
				res_val["tipo_for"] = "range"
				res_val["loop_var"] = loop_var
				res_val["range_args"] = args_range
			return res_val

		if args_range.size() == 2 or args_range.size() == 3:
			for a in args_range:
				if not _es_expresion_valida(a):
					return _error_de_linea(
						numero_linea,
						contenido,
						"Argumento inválido en range(): '" + a + "'."
					)
			return {
				"ok": true,
				"tipo_for": "range_ext",
				"loop_var": loop_var,
				"range_args": args_range,
				"repeticiones": 1
			}

		return _error_de_linea(
			numero_linea,
			contenido,
			"range() acepta 1, 2 o 3 argumentos: range(fin), range(inicio, fin) o range(inicio, fin, paso)."
		)

	# Comprobar iteración sobre listas: for <var> in <lista_o_identificador>:
	var expresion_lista := RegEx.new()
	var patron_lista := "^(?i)for\\s+([A-Za-z_][A-Za-z0-9_]*)\\s+in\\s+(.+):$"
	if expresion_lista.compile(patron_lista) == OK:
		var coincidencia_lista := expresion_lista.search(contenido)
		if coincidencia_lista != null:
			var loop_var := coincidencia_lista.get_string(1).strip_edges()
			var iterable := coincidencia_lista.get_string(2).strip_edges()

			if not _es_identificador_valido(loop_var):
				return _error_de_linea(
					numero_linea,
					contenido,
					"'" + loop_var + "' no es un nombre de variable válido para el bucle for."
				)

			if _es_lista_valida(iterable):
				var elems := _parsear_elementos_lista(iterable)
				return {
					"ok": true,
					"tipo_for": "lista",
					"loop_var": loop_var,
					"list_literal": elems,
					"repeticiones": elems.size()
				}
			elif _es_identificador_valido(iterable):
				return {
					"ok": true,
					"tipo_for": "lista",
					"loop_var": loop_var,
					"list_var": iterable,
					"repeticiones": 1
				}
			else:
				return _error_de_linea(
					numero_linea,
					contenido,
					"El bucle for debe iterar sobre range(...) o una lista válida (ej. for x in ruta:)."
				)

	return _error_de_linea(
		numero_linea,
		contenido,
		"Usa el formato: for ciclo in range(10): o for elemento in lista:"
	)


func _validar_repeticiones_for(repeticiones: int, contenido: String, numero_linea: int) -> Dictionary:
	if repeticiones <= 0:
		return _error_de_linea(
			numero_linea,
			contenido,
			"range() debe contener un número mayor que cero."
		)

	if repeticiones > MAX_FOR_ITER:
		return _error_de_linea(
			numero_linea,
			contenido,
			"Por seguridad, el bucle no puede superar %d repeticiones." % MAX_FOR_ITER
		)

	return {
		"ok": true,
		"repeticiones": repeticiones,
		"range_var": ""
	}

func _analizar_if(contenido: String, numero_linea: int) -> Dictionary:
	if not contenido.ends_with(":"):
		return _error_de_linea(
			numero_linea,
			contenido,
			"Falta el carácter de dos puntos ':' al final del condicional if."
		)
	var condicion := contenido.substr(3, contenido.length() - 4).strip_edges()
	var val := _validar_condicion(condicion)
	if not val["ok"]:
		return _error_de_linea(numero_linea, contenido, val["message"])
	return {
		"ok": true,
		"condition": condicion,
		"inverted": false
	}


func _analizar_elif(contenido: String, numero_linea: int) -> Dictionary:
	if not contenido.ends_with(":"):
		return _error_de_linea(
			numero_linea,
			contenido,
			"Falta el carácter de dos puntos ':' al final del condicional elif."
		)
	var condicion := contenido.substr(5, contenido.length() - 6).strip_edges()
	var val := _validar_condicion(condicion)
	if not val["ok"]:
		return _error_de_linea(numero_linea, contenido, val["message"])
	return {
		"ok": true,
		"condition": condicion,
		"inverted": false
	}

func _crear_resultado(codigo: String) -> Dictionary:
	return {
		"code": codigo,
		"success": false,
		"error_type": "",
		"error_message": "",
		"errors": [],
		"commands_used": [],
		"commands_data": [],
		"variables_defined": [],
		"variables_used": [],
		"functions_defined": [],
		"functions_defined_with_params": [],
		"functions_called": [],
		"functions_called_with_args": [],
		"command_count": 0,
		"movement_count": 0,
		"loop_count": 0,
		"loop_iterations": 0,
		"minerals_collected": 0,
		"minerals_transferred": 0,
		"loop_minerals_collected": 0,
		"if_evaluations": 0,
		"if_branch_taken": false,
		"else_branch_taken": false,
		"duration_seconds": 0.0,
		"objective_id": MissionService.objective_id,
		"objective_completed": false
	}


func _error_de_linea(
	numero: int,
	contenido: String,
	mensaje: String
) -> Dictionary:
	return {
		"ok": false,
		"error": {
			"type": "sintaxis",
			"line": numero,
			"content": contenido,
			"message": mensaje
		}
	}


func _finalizar(resultado: Dictionary) -> void:
	resultado["duration_seconds"] = (
		Time.get_ticks_msec() - _tiempo_inicio_msec
	) / 1000.0

	# Una misión completada en vivo ya puede haber activado la siguiente.
	if MissionService.objective_id == _objective_id_at_start:
		MissionService.evaluar_programa(resultado)
	var completed_missions := MissionService.get_completed_missions()
	var objective_is_completed := (
		(
			MissionService.objective_id == _objective_id_at_start
			and MissionService.objective_completed
		)
		or _objective_id_at_start in completed_missions
	)
	resultado["objective_id"] = _objective_id_at_start
	resultado["objective_completed"] = (
		not _objective_completed_at_start
		and objective_is_completed
	)

	ejecutando = false
	modo_paso_a_paso = false
	esperando_paso = false

	print(
		"Misión: ",
		resultado["objective_id"],
		" | Completada: ",
		resultado["objective_completed"]
	)

	ejecucion_finalizada.emit(resultado)

func _analizar_while(contenido: String, numero_linea: int) -> Dictionary:
	if not contenido.ends_with(":"):
		return _error_de_linea(
			numero_linea,
			contenido,
			"Falta el carácter de dos puntos ':' al final del bucle while."
		)

	var condicion := contenido.substr(5, contenido.length() - 6).strip_edges()
	var val := _validar_condicion(condicion)
	if not val["ok"]:
		return _error_de_linea(numero_linea, contenido, val["message"])

	return {
		"ok": true,
		"condition": condicion,
		"inverted": false
	}
