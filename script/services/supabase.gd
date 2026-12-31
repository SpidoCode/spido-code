extends Node

signal login_succeeded(user: Dictionary)
signal login_failed(message: String)
signal signup_succeeded(user: Dictionary, has_session: bool)
signal signup_failed(message: String)
signal password_recovery_sent
signal password_recovery_failed(message: String)
signal session_refreshed
signal session_refresh_failed(message: String)
signal signed_out

const SUPABASE_URL := "https://ulivinilxszdyazignbi.supabase.co"
const SUPABASE_KEY := "sb_publishable_Nk8m4AZRU1ffH6gJCF45pw_KI-H6-LK"
const MAX_EMAIL_LENGTH := 254
const MAX_PASSWORD_LENGTH := 128
var http_request: HTTPRequest
var access_token := ""
var refresh_token := ""
var current_user: Dictionary = {}
var pending_operation := ""

func _ready() -> void:
	http_request = HTTPRequest.new()
	add_child(http_request)
	http_request.request_completed.connect(_on_request_completed)

func sign_up(email: String, password: String) -> bool:
	return _start_auth_request("signup", SUPABASE_URL + "/auth/v1/signup", email, password)

func sign_in(email: String, password: String) -> bool:
	return _start_auth_request("login", SUPABASE_URL + "/auth/v1/token?grant_type=password", email, password)

func _password_recovery_url() -> String:
	var redirect_to := "https://www.spidocode.com/reset-password".uri_encode()
	return SUPABASE_URL + "/auth/v1/recover?redirect_to=" + redirect_to

func send_password_recovery(email: String) -> bool:
	if pending_operation != "":
		return false
	var clean_email := email.strip_edges()
	if not is_valid_email(clean_email):
		password_recovery_failed.emit("Escribe un correo electrónico válido.")
		return false
	pending_operation = "password_recovery"
	var headers := PackedStringArray([
		"apikey: " + SUPABASE_KEY,
		"Content-Type: application/json",
		"Accept: application/json"
	])
	var error := http_request.request(
		_password_recovery_url(),
		headers,
		HTTPClient.METHOD_POST,
		JSON.stringify({"email": clean_email})
	)
	if error != OK:
		pending_operation = ""
		password_recovery_failed.emit("No se pudo iniciar la conexión con Supabase.")
		return false
	return true

func test_connection() -> bool:
	if pending_operation != "":
		return false
	pending_operation = "connection_test"
	var headers := PackedStringArray(["apikey: " + SUPABASE_KEY, "Accept: application/json"])
	var error := http_request.request(SUPABASE_URL + "/rest/v1/connection_test?select=*", headers, HTTPClient.METHOD_GET)
	if error != OK:
		pending_operation = ""
		return false
	return true

func get_current_user() -> Dictionary:
	return current_user.duplicate(true)

func get_current_user_id() -> String:
	return str(current_user.get("id", ""))

func is_authenticated() -> bool:
	return not access_token.is_empty() and not current_user.is_empty()

static func is_valid_uuid(value: String) -> bool:
	var limpio := value.strip_edges()
	if limpio.length() != 36:
		return false
	var regex := RegEx.new()
	if regex.compile("^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$") != OK:
		return false
	return regex.search(limpio) != null

static func is_valid_email(email: String) -> bool:
	var limpio := email.strip_edges()
	if limpio.is_empty() or limpio.length() > MAX_EMAIL_LENGTH:
		return false
	if limpio.contains(" ") or limpio.contains("\n") or limpio.contains("\r") or limpio.contains("\t"):
		return false
	var partes := limpio.split("@")
	if partes.size() != 2:
		return false
	var local := partes[0]
	var dominio := partes[1]
	if local.is_empty() or dominio.length() < 3 or not dominio.contains("."):
		return false
	if dominio.begins_with(".") or dominio.ends_with(".") or dominio.contains(".."):
		return false
	return true

func get_rest_url(resource: String) -> String:
	var limpio := resource.strip_edges().trim_prefix("/")
	var regex := RegEx.new()
	if regex.compile("^[a-zA-Z0-9_-]+$") != OK or regex.search(limpio) == null:
		push_error("Recurso REST inválido: " + resource)
		return ""
	return SUPABASE_URL + "/rest/v1/" + limpio

func get_authenticated_headers(additional_headers: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	if not is_authenticated():
		return PackedStringArray()
	var headers := PackedStringArray([
		"apikey: " + SUPABASE_KEY,
		"Authorization: Bearer " + access_token,
		"Content-Type: application/json",
		"Accept: application/json"
	])
	headers.append_array(additional_headers)
	return headers

func sign_out() -> void:
	var token := access_token
	access_token = ""
	refresh_token = ""
	current_user = {}
	signed_out.emit()
	if token.is_empty() or pending_operation != "":
		return
	pending_operation = "logout"
	var headers := PackedStringArray(["apikey: " + SUPABASE_KEY, "Authorization: Bearer " + token, "Content-Type: application/json"])
	var error := http_request.request(SUPABASE_URL + "/auth/v1/logout", headers, HTTPClient.METHOD_POST)
	if error != OK:
		pending_operation = ""

func refresh_session() -> bool:
	if pending_operation != "" or refresh_token.is_empty():
		return false
	pending_operation = "refresh"
	var headers := PackedStringArray([
		"apikey: " + SUPABASE_KEY,
		"Content-Type: application/json",
		"Accept: application/json"
	])
	var error := http_request.request(
		SUPABASE_URL + "/auth/v1/token?grant_type=refresh_token",
		headers,
		HTTPClient.METHOD_POST,
		JSON.stringify({"refresh_token": refresh_token})
	)
	if error != OK:
		pending_operation = ""
		_emit_failure("refresh", "No se pudo renovar la sesión.")
		return false
	return true

func _start_auth_request(operation: String, endpoint: String, email: String, password: String) -> bool:
	if pending_operation != "":
		return false
	var clean_email := email.strip_edges()
	if not is_valid_email(clean_email):
		_emit_failure(operation, "Correo electrónico inválido.")
		return false
	if password.is_empty() or password.length() > MAX_PASSWORD_LENGTH:
		_emit_failure(operation, "Contraseña inválida.")
		return false
	pending_operation = operation
	var headers := PackedStringArray(["apikey: " + SUPABASE_KEY, "Content-Type: application/json", "Accept: application/json"])
	var error := http_request.request(endpoint, headers, HTTPClient.METHOD_POST, JSON.stringify({"email": clean_email, "password": password}))
	if error != OK:
		pending_operation = ""
		_emit_failure(operation, "No se pudo iniciar la conexión con Supabase.")
		return false
	return true

func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var operation := pending_operation
	pending_operation = ""
	var data = JSON.parse_string(body.get_string_from_utf8())
	if result != HTTPRequest.RESULT_SUCCESS:
		if operation == "logout":
			return
		if operation == "connection_test":
			print("No se pudo conectar con Supabase.")
			return
		_emit_failure(operation, "No se pudo conectar con Supabase.")
		return
	if response_code < 200 or response_code >= 300:
		if operation == "logout":
			return
		if operation == "connection_test":
			print("Error conectando con Supabase. Código HTTP: ", response_code)
			return
		_emit_failure(operation, _extract_error_message(data))
		return
	if typeof(data) != TYPE_DICTIONARY:
		if operation == "connection_test":
			print("Error en la respuesta de conexión con Supabase.")
			return
		_emit_failure(operation, "Supabase devolvió una respuesta inesperada.")
		return
	if operation == "connection_test":
		print("SpidoCode conectado correctamente a Supabase.")
		return
	if operation == "password_recovery":
		password_recovery_sent.emit()
		return
	var user_data: Dictionary = data.get("user", {})
	var new_access_token := str(data.get("access_token", ""))
	if not new_access_token.is_empty():
		access_token = new_access_token
		refresh_token = str(data.get("refresh_token", refresh_token))
		if not user_data.is_empty():
			current_user = user_data
	if operation == "refresh":
		if new_access_token.is_empty():
			access_token = ""
			refresh_token = ""
			current_user = {}
			session_refresh_failed.emit("La sesión expiró. Vuelve a iniciar sesión.")
			signed_out.emit()
		else:
			session_refreshed.emit()
		return
	if operation == "login":
		login_succeeded.emit(current_user)
	else:
		signup_succeeded.emit(user_data, not new_access_token.is_empty())

func _extract_error_message(data) -> String:
	if typeof(data) == TYPE_DICTIONARY:
		for key in ["msg", "message", "error_description", "error"]:
			if data.has(key) and not str(data[key]).is_empty():
				return str(data[key])
	return "La operación de autenticación no pudo completarse."

func _emit_failure(operation: String, message: String) -> void:
	if operation == "login":
		login_failed.emit(message)
	elif operation == "password_recovery":
		password_recovery_failed.emit(message)
	elif operation == "refresh":
		access_token = ""
		refresh_token = ""
		current_user = {}
		session_refresh_failed.emit(message)
		signed_out.emit()
	else:
		signup_failed.emit(message)
