-- Діагностика джерела тривог: що відповідає siren.pp.ua. Нічого не змінює. (2)
do $$
declare r text := E'\n';
begin
  r := r || coalesce((select string_agg(to_char(created at time zone 'Europe/Kyiv', 'HH24:MI:SS') || ' ' || coalesce(status_code::text, '-') || ' ' || coalesce(content_type, '') || ' ' || coalesce(error_msg, '') || ' | ' || left(coalesce(content, ''), 300) || ' | ' || left(coalesce(headers::text, ''), 500), E'\n') from (select * from net._http_response order by id desc limit 3) x), 'порожньо') || E'\n';
  r := r || coalesce((select string_agg(p.what || ': ' || coalesce(h.status_code::text, '-') || ' enc=' || coalesce(h.headers->>'Content-Encoding', '-') || ' ' || coalesce(h.error_msg, '') || ' ' || left(coalesce(h.content, ''), 160), E'\n' order by p.id) from public.air_probe p left join net._http_response h on h.id = p.id), '') || E'\n';
  r := r || 'pg_net ' || (select extversion from pg_extension where extname = 'pg_net') || ', pg_cron ' || (select extversion from pg_extension where extname = 'pg_cron') || E'\n';
  r := r || 'стан: ' || (select string_agg(coalesce(last_ok::text, '-') || ' / ' || coalesce(last_error, '-'), '; ') from public.air_regions) || ', тривог ' || (select count(*) from public.air_alarms) || E'\n';
  raise exception '%', r;
end $$;
