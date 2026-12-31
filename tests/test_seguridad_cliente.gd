extends SceneTree

func _initialize() -> void:
	call_deferred("comprobar")

func comprobar() -> void:
	var supabase = root.get_node("Supabase")
	var progress = root.get_node("ProgressService")
	var executor = root.get_node("CodeExecutor")
	var ok := true

	# 1. Validación estricta de UUID (previene inyección en filtros PostgREST)
	ok = ok and supabase.is_valid_uuid("550e8400-e29b-41d4-a716-446655440000")
	ok = ok and not supabase.is_valid_uuid("")
	ok = ok and not supabase.is_valid_uuid("123' OR '1'='1")
	ok = ok and not supabase.is_valid_uuid("550e8400-e29b-41d4-a716-446655440000&select=*")
	ok = ok and not supabase.is_valid_uuid("../player_progress")

	# 2. Validación de email y longitud
	ok = ok and supabase.is_valid_email("jugador@spidocode.com")
	ok = ok and not supabase.is_valid_email("jugador")
	ok = ok and not supabase.is_valid_email("jugador@dominio")
	ok = ok and not supabase.is_valid_email("jugador@spidocode.com\r\nBcc:evil@test.com")
	ok = ok and not supabase.is_valid_email("a".repeat(250) + "@test.com")

	# 3. Validación de nombre de recurso REST
	ok = ok and supabase.get_rest_url("player_progress") == supabase.SUPABASE_URL + "/rest/v1/player_progress"
	ok = ok and supabase.get_rest_url("player_progress?select=*") == ""
	ok = ok and supabase.get_rest_url("../auth/v1/users") == ""

	# 4. Rechazo de credenciales inválidas sin disparar HTTP
	ok = ok and not supabase.sign_in("correo-invalido", "123456")
	ok = ok and supabase.pending_operation.is_empty()
	ok = ok and not supabase.sign_in("jugador@spidocode.com", "a".repeat(129))
	ok = ok and supabase.pending_operation.is_empty()
	ok = ok and not supabase.send_password_recovery("no-es-correo")
	ok = ok and supabase.pending_operation.is_empty()

	# 5. ProgressService rechaza user_id no UUID sin petición remota
	supabase.access_token = "token-falso"
	supabase.current_user = {"id": "id-invalido' OR 1=1"}
	ok = ok and not progress.load_progress()
	ok = ok and progress.pending_operation.is_empty()
	supabase.access_token = ""
	supabase.current_user = {}

	# 6. CodeExecutor rechaza programas que superen MAX_CODE_LENGTH
	var codigo_largo := "spid.minar()\n".repeat(1500)
	var res: Dictionary = await executor.ejecutar_codigo(codigo_largo, Callable(), Callable(), false)
	ok = ok and not res.get("success", true)
	ok = ok and res.get("error_type", "") == "limite_codigo"

	if ok:
		print("PASS: 6 grupos de validaciones de seguridad cliente pasaron.")
	else:
		push_error("FAIL: alguna validación de seguridad cliente falló.")
	quit(0 if ok else 1)
