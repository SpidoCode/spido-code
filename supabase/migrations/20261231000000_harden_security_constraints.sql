-- Archivo de referencia (NO ejecutado automáticamente en Supabase remoto).
-- Revísalo en el SQL Editor de Supabase antes de aplicarlo.
-- Complementa las políticas RLS ya existentes en:
--   - 20260829000000_create_player_progress.sql
--   - 20260907000000_add_learning_progress.sql.txt
--   - 20260915000000_create_player_attempts.sql

begin;

-- 1. Límites de tamaño y rangos en player_progress (frena payloads gigantes y valores absurdos)
alter table public.player_progress
    drop constraint if exists player_progress_mission_id_len,
    add constraint player_progress_mission_id_len
        check (char_length(current_mission_id) between 1 and 64);

alter table public.player_progress
    drop constraint if exists player_progress_map_tier_max,
    add constraint player_progress_map_tier_max
        check (map_tier <= 20);

alter table public.player_progress
    drop constraint if exists player_progress_minerals_ship_max,
    add constraint player_progress_minerals_ship_max
        check (minerals_ship <= 100000000);

alter table public.player_progress
    drop constraint if exists player_progress_json_size_limits,
    add constraint player_progress_json_size_limits
        check (
            pg_column_size(unlocked_syntax) <= 4096
            and pg_column_size(completed_missions) <= 8192
            and pg_column_size(unlocked_knowledge) <= 4096
            and pg_column_size(hardware_upgrades) <= 4096
        );

-- 2. Límites de tamaño y duración en player_attempts
alter table public.player_attempts
    drop constraint if exists player_attempts_objective_id_len,
    add constraint player_attempts_objective_id_len
        check (char_length(objective_id) between 1 and 64);

alter table public.player_attempts
    drop constraint if exists player_attempts_error_type_len,
    add constraint player_attempts_error_type_len
        check (char_length(error_type) <= 64);

alter table public.player_attempts
    drop constraint if exists player_attempts_duration_max,
    add constraint player_attempts_duration_max
        check (duration_seconds <= 86400);

-- 3. Asegurar RLS si existe la tabla de prueba connection_test
do $$
begin
    if to_regclass('public.connection_test') is not null then
        execute 'alter table public.connection_test enable row level security';
        execute 'revoke insert, update, delete on table public.connection_test from anon, authenticated';
    end if;
end
$$;

commit;
