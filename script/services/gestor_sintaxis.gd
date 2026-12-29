extends Node

const ERROR_SINTAXIS_BLOQUEADA := "Sintaxis no adquirida. Visita la Nave para comprar esta mejora."

# false: la mejora todavia no fue adquirida.
# true: la mejora fue comprada y puede superar este validador.
var sintaxis_desbloqueada: Dictionary = {
	"for": false,
	"while": false,
	"if": false,
	"else": false,
	"in range": false,
	"tamano_mundo": false,
	"listas": false,
	"def": false,
	"parametros_def": false,
	"tiene_espacio": false,
}

const CLAVES_CONOCIDAS := ["for", "while", "if", "else", "in range", "tamano_mundo", "listas", "def", "parametros_def", "tiene_espacio"]


# Restaura únicamente las mejoras de sintaxis que conoce el juego. Las claves
# ausentes conservan un valor seguro: bloqueadas.
func aplicar_sintaxis_desbloqueada(data: Dictionary) -> void:
	for palabra_clave in CLAVES_CONOCIDAS:
		sintaxis_desbloqueada[palabra_clave] = data.get(palabra_clave, false) == true


# Elimina comentarios (#...) y literales entre comillas para evitar falsos positivos
# al validar palabras clave u operadores en codigo Spid.
func _limpiar_comentarios_y_strings(codigo: String) -> String:
	var salida := ""
	var en_comentario := false
	var comilla := ""
	var i := 0
	while i < codigo.length():
		var c := codigo[i]
		if en_comentario:
			if c == "\n":
				en_comentario = false
				salida += c
			i += 1
			continue
		if not comilla.is_empty():
			if c == "\n":
				comilla = ""
				salida += c
			elif c == comilla and (i == 0 or codigo[i - 1] != "\\"):
				comilla = ""
				salida += " "
			i += 1
			continue
		if c == "#":
			en_comentario = true
			i += 1
			continue
		if c == '"' or c == "'":
			comilla = c
			salida += " "
			i += 1
			continue
		salida += c
		i += 1
	return salida


# Se ejecuta antes del parser actual. Si encuentra una mejora bloqueada,
# detiene el procesamiento completo del codigo ingresado.
func validar_codigo(codigo: String) -> bool:
	var res := validar_codigo_detallado(codigo)
	if not res.get("ok", false):
		print(ERROR_SINTAXIS_BLOQUEADA)
		return false
	return true


func validar_codigo_detallado(codigo: String) -> Dictionary:
	var codigo_sin_ruido := _limpiar_comentarios_y_strings(codigo)
	var codigo_normalizado := codigo_sin_ruido.to_lower()

	for palabra_clave in sintaxis_desbloqueada:
		if sintaxis_desbloqueada[palabra_clave]:
			continue

		if palabra_clave == "listas":
			if ("[" in codigo_sin_ruido and "]" in codigo_sin_ruido) or _contiene_palabra_clave(codigo_normalizado, "len") or ".append(" in codigo_normalizado or ".pop(" in codigo_normalizado:
				return {"ok": false, "bloqueada": "listas", "message": "Las listas ([...], len, append, pop) se desbloquean al adquirir el Sector 4×3."}
			continue

		if palabra_clave == "if":
			if (
				_contiene_palabra_clave(codigo_normalizado, "if")
				or _contiene_palabra_clave(codigo_normalizado, "elif")
				or _contiene_palabra_clave(codigo_normalizado, "and")
				or _contiene_palabra_clave(codigo_normalizado, "or")
				or "&" in codigo_sin_ruido
				or "|" in codigo_sin_ruido
			):
				return {"ok": false, "bloqueada": "if", "message": "Los condicionales (if / elif) y operadores lógicos (and / or) se desbloquean con el Sector 2×3."}
			continue

		if palabra_clave == "for":
			if _contiene_palabra_clave(codigo_normalizado, "for"):
				return {"ok": false, "bloqueada": "for", "message": "El bucle 'for' se desbloquea al adquirir el Sector 3×3."}
			continue

		if palabra_clave == "tamano_mundo":
			if (
				_contiene_palabra_clave(codigo_normalizado, "tamano_mundo")
				or _contiene_palabra_clave(codigo_normalizado, "break")
				or _contiene_palabra_clave(codigo_normalizado, "continue")
			):
				return {"ok": false, "bloqueada": "tamano_mundo", "message": "spid.tamano_mundo(), 'break' y 'continue' se desbloquean al adquirir Telemetría Dinámica."}
			continue

		if palabra_clave == "def":
			if _contiene_palabra_clave(codigo_normalizado, "def") or _contiene_palabra_clave(codigo_normalizado, "return"):
				return {"ok": false, "bloqueada": "def", "message": "Las funciones ('def' y 'return') se desbloquean al adquirir el Sector 4×4."}
			continue

		if palabra_clave == "parametros_def":
			var regex_param := RegEx.new()
			if regex_param.compile("(?i)def\\s+[A-Za-z_][A-Za-z0-9_]*\\s*\\([^)]+\\)\\s*:") == OK:
				if regex_param.search(codigo_sin_ruido) != null:
					return {"ok": false, "bloqueada": "parametros_def", "message": "Los parámetros en funciones 'def nombre(param):' se desbloquean al adquirir el Sector 5×4."}
			continue

		if _contiene_palabra_clave(codigo_normalizado, palabra_clave):
			return {"ok": false, "bloqueada": palabra_clave, "message": "La estructura '%s' todavía no está desbloqueada. Visita Mejoras." % palabra_clave}

	return {"ok": true}


# API publica para la Nave/Tienda.
# Ejemplo: GestorSintaxis.desbloquear_sintaxis("for")
func desbloquear_sintaxis(palabra_clave: String) -> bool:
	var palabra_normalizada := _normalizar_palabra_clave(palabra_clave)

	if not sintaxis_desbloqueada.has(palabra_normalizada):
		return false

	sintaxis_desbloqueada[palabra_normalizada] = true
	return true


func esta_desbloqueada(palabra_clave: String) -> bool:
	var palabra_normalizada := _normalizar_palabra_clave(palabra_clave)
	return sintaxis_desbloqueada.get(palabra_normalizada, false)


func get_sintaxis_desbloqueada() -> Dictionary:
	return sintaxis_desbloqueada.duplicate(true)


func _contiene_palabra_clave(codigo: String, palabra_clave: String) -> bool:
	var expresion := RegEx.new()
	var partes := palabra_clave.split(" ", false)
	var patron := "\\b" + "\\s+".join(partes) + "\\b"

	if expresion.compile(patron) != OK:
		return false

	return expresion.search(codigo) != null


func _normalizar_palabra_clave(palabra_clave: String) -> String:
	var partes := palabra_clave.strip_edges().to_lower().split(" ", false)
	return " ".join(partes)
