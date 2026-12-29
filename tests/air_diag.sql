-- Діагностика джерела тривог: що відповідає siren.pp.ua. Нічого не змінює. (2)
do $$
declare r text := E'\n';
begin
  r := r || coalesce((select string_agg(to_char(created at time zone 'Europe/Kyiv', 'HH24:MI:SS') || ' ' || coalesce(status_code::text, '-') || ' ' || coalesce(content_type, '') || ' ' || coalesce(error_msg, '') || ' | ' || left(coalesce(content, ''), 300) || ' | ' || left(coalesce(headers::text, ''), 500), E'\n') from (select * from net._http_response order by id desc limit 3) x), 'порожньо') || E'\n';
  r := r || 'pg_net ' || (select extversion from pg_extension where extname = 'pg_net') || ', pg_cron ' || (select extversion from pg_extension where extname = 'pg_cron') || E'\n';
  r := r || 'стан: ' || (select string_agg(coalesce(last_ok::text, '-') || ' / ' || coalesce(last_error, '-'), '; ') from public.air_regions) || ', тривог ' || (select count(*) from public.air_alarms) || E'\n';
  r := r || (select pg_get_functiondef(p.oid) from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'net' and p.proname = 'http_get');
  raise exception '%', r;
end $$;
