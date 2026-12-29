-- Етап 35: тривоги Чорноморська. Відкочується. Перший рядок показує стан наживо.
do $$
declare aid uuid; adm text; r text := E'\n'; j jsonb;
begin
  r := r || '0 джерело: ' || (select string_agg(id || ' ' || coalesce(to_char(last_ok at time zone 'Europe/Kyiv', 'DD.MM HH24:MI:SS'), 'ще ні') || coalesce(' помилка ' || last_error, ''), '; ' order by id) from public.air_regions) || E'\n';
  r := r || '0 тривог у базі: ' || (select coalesce(string_agg(region_id || ': ' || n, ', '), '0') from (select region_id, count(*) n from public.air_alarms group by 1 order by 1) x)
         || '; остання: ' || coalesce((select to_char(start_at at time zone 'Europe/Kyiv', 'DD.MM HH24:MI:SS') || '-' || coalesce(to_char(end_at at time zone 'Europe/Kyiv', 'HH24:MI:SS'), 'триває') from public.air_alarms order by start_at desc limit 1), 'немає') || E'\n';
  r := r || '0 зараз: тривога ' || exists (select 1 from public.air_alarms a where a.end_at is null and now() < public._air_end(a)) || ', ручних позначок ' || (select count(*) from public.lesson_breaks)
         || ', 29.12 о 12:50 урок 7А: ' || public._in_lesson('7А', '2026-12-29 12:50+02') || ', 24.12 о 12:20: ' || public._in_lesson('7А', '2026-12-24 12:20+02') || E'\n';
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token(); insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  insert into public.air_regions (id, title) values (104, 'тест'), (18, 'тест'); delete from public.air_alarms; delete from public.lesson_breaks; delete from public.lesson_days; delete from public.lesson_slots;
  insert into public.lesson_slots (class_label, dow, t_start, t_end) values ('7А', 2, '12:45', '13:15');
  perform public._air_store(104, '[{"alarms":[{"startDate":"2026-12-22T10:50:00Z","endDate":"2026-12-22T11:00:00Z","isContinue":false,"alertType":"AIR"},{"startDate":"2026-12-22T11:05:00Z","endDate":"2026-12-22T11:10:00Z","isContinue":false,"alertType":"INFO"},{"startDate":"2026-12-22T03:00:00Z","endDate":"2026-12-22T03:10:00Z","isContinue":false,"alertType":"AIR"}]}]', now());
  r := r || '1 до тривоги урок, під час — ні, після — урок: ' || (public._in_lesson('7А', '2026-12-22 12:46+02') and not public._in_lesson('7А', '2026-12-22 12:55+02') and public._in_lesson('7А', '2026-12-22 13:06+02')) || E'\n';
  perform public._air_store(969, '[{"alarms":[{"startDate":"2026-12-22T10:55:00Z","endDate":"2026-12-22T11:02:00Z","isContinue":false,"alertType":"ARTILLERY"}]}]', now());
  j := public.admin_day(adm);
  r := r || '2 рівні зведено, нічна не показана: ' || (jsonb_array_length(j->'breaks') = 1 and (j->'breaks'->0->>'auto')::boolean and (j->'breaks'->0->>'end')::timestamptz = '2026-12-22T11:02:00Z') || E'\n';
  perform public._air_store(18, jsonb_build_array(jsonb_build_object('alarms', jsonb_build_array(jsonb_build_object('startDate', now() - interval '20 minutes', 'endDate', '0001-01-01T00:00:00', 'isContinue', true, 'alertType', 'AIR')))), now());
  r := r || '3 триває: ' || (public.admin_day(adm)->'air'->>'open' is not null) || E'\n';
  update public.air_regions set last_ok = now() - interval '1 hour' where id = 18;
  r := r || '4 джерело мовчить годину — тривога не зависає: ' || (public.admin_day(adm)->'air'->>'open' is null and not (public.admin_day(adm)->'air'->>'ok')::boolean) || E'\n';
  perform public._air_store(18, '[]', now());
  r := r || '5 зникла зі списку — закрита: ' || (not exists (select 1 from public.air_alarms where end_at is null)) || E'\n';
  begin perform public._air_store(18, '{"x":1}', now()); r := r || E'6 ПОМИЛКА\n'; exception when others then r := r || E'6 дивна відповідь: відхилено\n'; end;
  set local role anon;
  begin perform 1 from public.air_alarms; r := r || E'7 ПОМИЛКА: таблицю видно\n'; exception when others then r := r || E'7 таблиці закриті\n'; end;
  r := r || '8 експорт: ' || jsonb_array_length(public.admin_alarms(adm)) || E' тривоги\n';
  perform public.admin_analytics(adm, null, null); perform public.admin_items(adm); r := r || E'9 звіти працюють\n';
  raise exception '%', r;
end $$;
