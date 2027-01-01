extends Node

signal progress_loaded(progress: Dictionary)
signal progress_load_failed(message: String)
signal progress_saved(progress: Dictionary)
signal progress_save_failed(message: String)

const RESOURCE := "player_progress"
const SELECT_FIELDS := (
	"user_id," +
	"minerals_ship," +
	"minerals_spid," +
	"map_tier," +
	"unlocked_syntax," +
	"current_mission_id," +
	"completed_missions," +
	"unlocked_knowledge," +
	"hardware_upgrades," +
	"created_at," +
	"updated_at"
)
const SAVE_DEBOUNCE_SECONDS := 0.75
const LOCAL_PROGRESS_PATH := "user://spidocode_local_progress.json"
const LOCAL_CODE_PATH := "user://spidocode_local_code.json"
const MAX_LOCAL_CODE_LENGTH := 16000
const MAX_LOCAL_SLOTS := 3
const SINTAXIS_CONOCIDAS := [
	"for",
	"while",
	"if",
	"else",
	"in range",
	"tamano_mundo",
	"listas",
	"def",
	"parametros_def",
	"tiene_espacio"
]
const CONOCIMIENTOS_CONOCIDOS := [
	"objeto",
	"metodo",
	"secuencia",
	"parametro",
	"condicion_not",
	"bucle_for",
	"condicional_if",
	"bucle_while",
	"variable",
	"funcion",
	"telemetria",
	"lista",
	"funciones",
	"parametros",
	"barrido_bidimensional",
	"protocolo_maestro"
]

const MEJORAS_HARDWARE_CONOCIDAS := [
	"drill_tier",
	"drill_speed",
	"cargo_capacity",
	"movement_speed",
	"scanner",
	"move_speed",
	"spid_capacity",
	"ship_capacity",
	"refinery_mult",
	"reactor_salto"
]

var local_progress_path := LOCAL_PROGRESS_PATH
var local_code_path := LOCAL_CODE_PATH
var local_persistence_enabled := true
var local_session_active := false
var active_slot: int = 1
var current_progress: Dictionary = {}
var http_request: HTTPRequest
var save_timer: Timer
var loading := false
var pending_operation := ""
var pending_user_id := ""
var pending_save_progress: Dictionary = {}
var save_in_flight_progress: Dictionary = {}
var save_debounce_elapsed := false
var _retry_after_refresh := false
var _pending_retry_operation := ""

func _ready() -> void:
	http_request = HTTPRequest.new()
	add_child(http_request)
	http_request.request_completed.connect(_on_request_completed)
	save_timer = Timer.new()
	save_timer.one_shot = true
	save_timer.wait_time = SAVE_DEBOUNCE_SECONDS
	add_child(save_timer)
	save_timer.timeout.connect(_on_save_debounce_timeout)
	Supabase.signed_out.connect(clear_progress)
	Supabase.session_refreshed.connect(_on_session_refreshed)
	Supabase.session_refresh_failed.connect(_on_session_refresh_failed)

func load_progress() -> bool:
	if pending_operation != "":
		return false
	if not Supabase.is_authenticated():
		_fail_load("Debes iniciar sesión para cargar progreso remoto.")
		return false
	pending_user_id = Supabase.get_current_user_id()
	if not Supabase.is_valid_uuid(pending_user_id):
		pending_user_id = ""
		_fail_load("No se pudo identificar al usuario autenticado.")
		return false
	loading = true
	pending_operation = "select"
	var query := "?user_id=eq." + pending_user_id.uri_encode() + "&select=" + SELECT_FIELDS + "&limit=1"
	var error := http_request.request(Supabase.get_rest_url(RESOURCE) + query, Supabase.get_authenticated_headers(), HTTPClient.METHOD_GET)
	if error != OK:
		_fail_load("No se pudo iniciar la carga del progreso.")
		return false
	return true


# Solicita un PATCH coalescido cuando hay sesión autenticada, o guarda localmente
# en user:// para partidas locales / offline sin generar peticiones HTTP.
func save_progress(progress: Dictionary) -> bool:
	var normalizado := _normalizar_progreso(progress)
	if not normalizado.is_empty():
		current_progress.merge(normalizado, true)

	if not Supabase.is_authenticated():
		if not local_persistence_enabled or normalizado.is_empty():
			return false
		return save_local_progress(current_progress)
	if normalizado.is_empty():
		_fail_save("El estado de progreso local no es válido para guardar.")
		return false
	if not has_loaded_progress() and not loading:
		_fail_save("No se puede guardar sin un progreso remoto cargado.")
		return false
	pending_save_progress = normalizado
	save_debounce_elapsed = false
	save_timer.start()
	return true


func has_loaded_progress() -> bool:
	return not current_progress.is_empty()


func has_local_session() -> bool:
	return local_session_active


func get_active_slot() -> int:
	return _normalizar_slot(active_slot)


func set_active_slot(slot_idx: int) -> void:
	active_slot = _normalizar_slot(slot_idx)


static func _normalizar_slot(slot_idx: int) -> int:
	return clampi(slot_idx, 1, MAX_LOCAL_SLOTS)


func _get_slot_progress_path(slot_idx: int) -> String:
	var s := _normalizar_slot(slot_idx)
	if s == 1:
		return local_progress_path
	return local_progress_path.get_basename() + "_slot%d.json" % s


static func _sector_label_para_tier(tier: int) -> String:
	match tier:
		0:
			return "1×1"
		1:
			return "1×3"
		2:
			return "2×3"
		3:
			return "3×3"
		4:
			return "4×3"
		5:
			return "4×4"
		6:
			return "5×4"
		7:
			return "5×5"
		8:
			return "6×5"
		9:
			return "6×6"
		10:
			return "6×7"
		11:
			return "7×7"
		12:
			return "8×7"
		13:
			return "8×8"
		_:
			return "Tier %d" % tier


func has_local_slot(slot_idx: int) -> bool:
	var path := _get_slot_progress_path(slot_idx)
	if not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var data = JSON.parse_string(file.get_as_text())
	return typeof(data) == TYPE_DICTIONARY and not data.is_empty()


func has_local_progress_file() -> bool:
	return has_local_slot(active_slot)


func has_any_local_progress() -> bool:
	for s in range(1, MAX_LOCAL_SLOTS + 1):
		if has_local_slot(s):
			return true
	return false


func get_first_empty_slot() -> int:
	for s in range(1, MAX_LOCAL_SLOTS + 1):
		if not has_local_slot(s):
			return s
	return 0


func get_local_slot_summary(slot_idx: int) -> Dictionary:
	var s := _normalizar_slot(slot_idx)
	var path := _get_slot_progress_path(s)
	if not FileAccess.file_exists(path):
		return {"exists": false, "slot": s}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"exists": false, "slot": s}
	var data = JSON.parse_string(file.get_as_text())
	if typeof(data) != TYPE_DICTIONARY or data.is_empty():
		return {"exists": false, "slot": s}
	var tier := int(data.get("map_tier", 0))
	return {
		"exists": true,
		"slot": s,
		"saved_at": str(data.get("saved_at", "")),
		"map_tier": tier,
		"sector_label": _sector_label_para_tier(tier),
		"minerals_ship": int(data.get("minerals_ship", 0)),
		"mission_id": str(data.get("current_mission_id", "recolectar_primer_mineral"))
	}


func save_local_progress(progress: Dictionary, slot_idx: int = -1) -> bool:
	if not local_persistence_enabled:
		return false
	var s := _normalizar_slot(active_slot if slot_idx <= 0 else slot_idx)
	var normalizado := _normalizar_progreso(progress)
	if normalizado.is_empty():
		return false
	active_slot = s
	current_progress.merge(normalizado, true)
	local_session_active = true
	var payload := current_progress.duplicate(true)
	payload["saved_at"] = Time.get_datetime_string_from_system(false, true).replace("T", " ").left(16)
	var path := _get_slot_progress_path(s)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("No se pudo abrir el archivo de guardado local: " + path)
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	file.flush()
	progress_saved.emit(get_current_progress())
	return true


func save_local_slot(slot_idx: int, progress: Dictionary, codigo: String = "") -> bool:
	var s := _normalizar_slot(slot_idx)
	if not save_local_progress(progress, s):
		return false
	save_local_code(codigo, "main", s)
	return true


func load_local_slot(slot_idx: int, emitir_senal: bool = true) -> bool:
	var s := _normalizar_slot(slot_idx)
	if not has_local_slot(s):
		return false
	var file := FileAccess.open(_get_slot_progress_path(s), FileAccess.READ)
	if file == null:
		return false
	var data = JSON.parse_string(file.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return false
	clear_progress()
	var normalizado := _normalizar_progreso(data)
	if normalizado.is_empty():
		return false
	active_slot = s
	current_progress = normalizado
	local_session_active = true
	if emitir_senal:
		progress_loaded.emit(get_current_progress())
	return true


func load_local_progress(emitir_senal: bool = true) -> bool:
	return load_local_slot(active_slot, emitir_senal)


func delete_local_slot(slot_idx: int) -> void:
	var s := _normalizar_slot(slot_idx)
	var path := _get_slot_progress_path(s)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	save_local_code("", "main", s)
	if s == active_slot:
		clear_progress()


func clear_local_save() -> void:
	delete_local_slot(active_slot)


func _code_owner_key(slot_idx: int = -1) -> String:
	var s := _normalizar_slot(active_slot if slot_idx <= 0 else slot_idx)
	var base := "guest"
	if Supabase.is_authenticated():
		var uid := Supabase.get_current_user_id()
		if Supabase.is_valid_uuid(uid):
			base = uid
	if s == 1:
		return base
	return "%s_slot_%d" % [base, s]


func save_local_code(codigo: String, slot: String = "main", save_slot: int = -1) -> bool:
	if not local_persistence_enabled:
		return false
	var data: Dictionary = {}
	if FileAccess.file_exists(local_code_path):
		var rf := FileAccess.open(local_code_path, FileAccess.READ)
		if rf != null:
			var parsed = JSON.parse_string(rf.get_as_text())
			if typeof(parsed) == TYPE_DICTIONARY:
				data = parsed
	var propietario := _code_owner_key(save_slot)
	var owner_dict: Dictionary = data.get(propietario, {}) if typeof(data.get(propietario, {})) == TYPE_DICTIONARY else {}
	owner_dict[slot] = codigo.left(MAX_LOCAL_CODE_LENGTH)
	data[propietario] = owner_dict
	var wf := FileAccess.open(local_code_path, FileAccess.WRITE)
	if wf == null:
		return false
	wf.store_string(JSON.stringify(data, "\t"))
	wf.flush()
	return true


func load_local_code(slot: String = "main", save_slot: int = -1) -> String:
	if not FileAccess.file_exists(local_code_path):
		return ""
	var rf := FileAccess.open(local_code_path, FileAccess.READ)
	if rf == null:
		return ""
	var parsed = JSON.parse_string(rf.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return ""
	var owner_dict = parsed.get(_code_owner_key(save_slot), {})
	if typeof(owner_dict) != TYPE_DICTIONARY:
		return ""
	return str(owner_dict.get(slot, ""))


func get_current_progress() -> Dictionary:
	return current_progress.duplicate(true)

func clear_progress() -> void:
	current_progress = {}
	pending_save_progress = {}
	save_in_flight_progress = {}
	save_debounce_elapsed = false
	loading = false
	pending_operation = ""
	pending_user_id = ""
	local_session_active = false
	_retry_after_refresh = false
	_pending_retry_operation = ""
	if save_timer != null:
		save_timer.stop()


func _on_save_debounce_timeout() -> void:
	save_debounce_elapsed = true
	_try_start_save()


func _try_start_save() -> void:
	if not save_debounce_elapsed or pending_save_progress.is_empty() or pending_operation != "":
		return
	if not Supabase.is_authenticated():
		return
	var user_id := Supabase.get_current_user_id()
	if not Supabase.is_valid_uuid(user_id):
		_fail_save("No se pudo identificar al usuario autenticado para guardar.")
		return
	save_in_flight_progress = pending_save_progress.duplicate(true)
	pending_save_progress = {}
	pending_operation = "update"
	pending_user_id = user_id
	save_debounce_elapsed = false
	var payload := _payload_remoto(save_in_flight_progress)
	var headers := Supabase.get_authenticated_headers(PackedStringArray(["Prefer: return=representation"]))
	var endpoint := Supabase.get_rest_url(RESOURCE) + "?user_id=eq." + user_id.uri_encode() + "&select=" + SELECT_FIELDS
	var error := http_request.request(endpoint, headers, HTTPClient.METHOD_PATCH, JSON.stringify(payload))
	if error != OK:
		_handle_request_failure("update", "No se pudo iniciar el guardado del progreso.")


func _create_initial_progress() -> void:
	pending_operation = "insert"
	var headers := Supabase.get_authenticated_headers(PackedStringArray(["Prefer: return=representation"]))
	var error := http_request.request(Supabase.get_rest_url(RESOURCE) + "?select=" + SELECT_FIELDS, headers, HTTPClient.METHOD_POST, JSON.stringify({"user_id": pending_user_id}))
	if error != OK:
		_fail_load("No se pudo crear el progreso inicial.")


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var operation := pending_operation
	if not Supabase.is_authenticated() or Supabase.get_current_user_id() != pending_user_id:
		clear_progress()
		if operation == "update":
			_fail_save("La sesión cambió mientras se procesaba el progreso.")
		else:
			_fail_load("La sesión cambió mientras se procesaba el progreso.")
		return
	if result != HTTPRequest.RESULT_SUCCESS:
		_handle_request_failure(operation, "Error de red al comunicarse con Supabase.")
		return
	if response_code == 401:
		if not _retry_after_refresh and not Supabase.refresh_token.is_empty() and Supabase.refresh_session():
			_retry_after_refresh = true
			_pending_retry_operation = operation
			loading = false
			pending_operation = ""
			pending_user_id = ""
			if operation == "update":
				if pending_save_progress.is_empty():
					pending_save_progress = save_in_flight_progress.duplicate(true)
				save_in_flight_progress = {}
				save_debounce_elapsed = true
			return
		_retry_after_refresh = false
		_pending_retry_operation = ""
		_handle_request_failure(operation, "La sesión ya no es válida. Vuelve a iniciar sesión.")
		return
	if response_code == 403:
		_handle_request_failure(operation, "No tienes permiso para acceder a este progreso.")
		return
	if response_code < 200 or response_code >= 300:
		_handle_request_failure(operation, "Supabase no pudo completar la operación de progreso.")
		return
	var data = JSON.parse_string(body.get_string_from_utf8())
	if typeof(data) != TYPE_ARRAY:
		_handle_request_failure(operation, "Supabase devolvió una respuesta de progreso inválida.")
		return
	if operation == "select" and data.is_empty():
		_create_initial_progress()
		return
	if data.is_empty() or typeof(data[0]) != TYPE_DICTIONARY:
		_handle_request_failure(operation, "No se recibió una fila de progreso válida.")
		return
	_handle_request_success(operation, data[0])


func _handle_request_success(operation: String, progress: Dictionary) -> void:
	loading = false
	pending_operation = ""
	pending_user_id = ""
	_retry_after_refresh = false
	_pending_retry_operation = ""
	if operation == "update":
		save_in_flight_progress = {}
		if pending_save_progress.is_empty():
			current_progress = progress.duplicate(true)
		else:
			# Conserva los cambios locales posteriores al PATCH confirmado.
			current_progress["user_id"] = progress.get("user_id", current_progress.get("user_id", ""))
			current_progress["created_at"] = progress.get("created_at", current_progress.get("created_at", ""))
			current_progress["updated_at"] = progress.get("updated_at", current_progress.get("updated_at", ""))
		progress_saved.emit(get_current_progress())
		_try_start_save()
		return
	current_progress = progress.duplicate(true)
	progress_loaded.emit(get_current_progress())
	_try_start_save()


func _handle_request_failure(operation: String, message: String) -> void:
	loading = false
	pending_operation = ""
	pending_user_id = ""
	if operation == "update":
		if pending_save_progress.is_empty():
			pending_save_progress = save_in_flight_progress.duplicate(true)
		save_in_flight_progress = {}
		_fail_save(message)
		return
	_fail_load(message)


func _fail_load(message: String) -> void:
	loading = false
	pending_operation = ""
	pending_user_id = ""
	progress_load_failed.emit(message)


func _fail_save(message: String) -> void:
	progress_save_failed.emit(message)


func _on_session_refreshed() -> void:
	var op := _pending_retry_operation
	_pending_retry_operation = ""
	if op == "select" or op == "insert":
		load_progress()
	elif op == "update":
		save_debounce_elapsed = true
		_try_start_save()


func _on_session_refresh_failed(message: String) -> void:
	var op := _pending_retry_operation
	_pending_retry_operation = ""
	_retry_after_refresh = false
	if op == "update":
		_fail_save(message)
	elif not op.is_empty():
		_fail_load(message)


func _normalizar_progreso(progress: Dictionary) -> Dictionary:
	var progreso_base: Dictionary = current_progress

	# Normalizar sintaxis desbloqueada.
	var sintaxis = progress.get(
		"unlocked_syntax",
		progreso_base.get("unlocked_syntax", {})
	)

	if typeof(sintaxis) != TYPE_DICTIONARY:
		return {}

	var sintaxis_normalizada: Dictionary = {}

	for clave in SINTAXIS_CONOCIDAS:
		sintaxis_normalizada[clave] = sintaxis.get(clave, false) == true

	# Normalizar misiones completadas.
	var misiones = progress.get(
			"completed_missions",
		progreso_base.get("completed_missions", [])
	)

	if typeof(misiones) != TYPE_ARRAY:
		return {}

	var misiones_normalizadas: Array = []

	for mision in misiones:
		if (
			typeof(mision) == TYPE_STRING
			and not mision.is_empty()
			and mision not in misiones_normalizadas
		):
			misiones_normalizadas.append(mision)

	# Normalizar conocimientos desbloqueados.
	var conocimientos = progress.get(
		"unlocked_knowledge",
		progreso_base.get(
			"unlocked_knowledge",
			["objeto", "metodo"]
		)
	)

	if typeof(conocimientos) != TYPE_ARRAY:
		return {}

	var conocimientos_normalizados: Array = []

	for conocimiento in conocimientos:
		if (
			typeof(conocimiento) == TYPE_STRING
			and conocimiento in CONOCIMIENTOS_CONOCIDOS
			and conocimiento not in conocimientos_normalizados
		):
			conocimientos_normalizados.append(conocimiento)

	# Normalizar mejoras de hardware.
	var mejoras = progress.get(
		"hardware_upgrades",
		progreso_base.get("hardware_upgrades", {})
	)

	if typeof(mejoras) != TYPE_DICTIONARY:
		return {}

	var mejoras_normalizadas: Dictionary = {}

	for mejora in MEJORAS_HARDWARE_CONOCIDAS:
				mejoras_normalizadas[mejora] = maxi(
			0,
			int(mejoras.get(mejora, 0))
		)

	# Normalizar misión actual.
	var mision_actual: String = str(
		progress.get(
			"current_mission_id",
			progreso_base.get(
				"current_mission_id",
				"recolectar_primer_mineral"
			)
		)
	).strip_edges().left(64)

	if mision_actual.is_empty():
		mision_actual = "recolectar_primer_mineral"

	var resultado := {
		"minerals_ship": maxi(
			0,
			int(progress.get(
				"minerals_ship",
				progreso_base.get("minerals_ship", 0)
			))
		),
		"minerals_spid": maxi(
			0,
			int(progress.get(
				"minerals_spid",
				progreso_base.get("minerals_spid", 0)
			))
		),
		"map_tier": maxi(
			0,
			int(progress.get(
				"map_tier",
				progreso_base.get("map_tier", 0)
			))
		),
		"unlocked_syntax": sintaxis_normalizada,
		"current_mission_id": mision_actual,
		"completed_missions": misiones_normalizadas,
		"unlocked_knowledge": conocimientos_normalizados,
		"hardware_upgrades": mejoras_normalizadas,
	}

	var colores = progress.get("minerals_by_color", progreso_base.get("minerals_by_color", {}))
	if typeof(colores) == TYPE_DICTIONARY and not colores.is_empty():
		resultado["minerals_by_color"] = {
			"verde": maxi(0, int(colores.get("verde", 0))),
			"morado": maxi(0, int(colores.get("morado", 0))),
			"azul": maxi(0, int(colores.get("azul", 0))),
		}

	return resultado


func _payload_remoto(progress: Dictionary) -> Dictionary:
	var copia := progress.duplicate(true)
	# minerals_by_color y metadatos locales se conservan en caché/local hasta migrar en Supabase.
	copia.erase("minerals_by_color")
	copia.erase("saved_at")
	return copia
