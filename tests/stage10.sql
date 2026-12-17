-- Аналітика. Відкочується.
do $$
declare aid uuid; r text := E'\n'; adm text; t text; sid uuid; tid uuid; tt text; x jsonb; me jsonb;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token();
  insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  set local role anon;
  sid := ((public.admin_create_student(adm, 'Аналітика Учень', 'CI-7'))->>'id')::uuid;
  tid := ((public.admin_create_student(adm, 'Аналітика Тест', 'CI-7'))->>'id')::uuid;
  t := (public.student_login((public.admin_reset_code(adm, sid))->>'code'))->>'token';
  tt := (public.student_login((public.admin_reset_code(adm, tid))->>'code'))->>'token';
  perform public.admin_set_test(adm, tid, true);
  perform public.student_ping(t, 'practice', 'pr17', 30);
  perform public.student_ping(t, 'lesson', 'urok1', 30);     -- друга вкладка одразу — не множить час
  perform public.student_ping(tt, 'editor', 'code', 30);
  perform public.student_ping('bad-token', 'editor', 'code', 30);
  perform public.admin_save_slots(adm, '[{"class":"CI-7","dow":1,"start":"08:00","end":"08:45"}]');
  x := public.admin_analytics(adm, current_date - 1, current_date + 1);
  me := (select e from jsonb_array_elements(x->'students') e where e->>'id' = sid::text);
  r := r || 'учень: total=' || (me->>'sec_total') || ' practice=' || (me->>'sec_practice') || ' outside=' || (me->>'sec_outside') || ' days=' || (me->>'days_active') || E'\n';
  r := r || 'тестовий у звіті: ' || exists (select 1 from jsonb_array_elements(x->'students') e where e->>'id' = tid::text) || E'\n';
  r := r || 'slots=' || (x->'slots')::text || ' daily=' || jsonb_array_length(x->'daily') || E'\n';
  r := r || 'overview test flag: ' || (select e->>'test_account' from jsonb_array_elements(public.admin_overview(adm)->'students') e where e->>'id' = tid::text) || E'\n';
  begin perform public.admin_analytics(t, null, null); r := r || E'ПОМИЛКА: учень бачить аналітику\n';
  exception when others then r := r || 'учень → аналітика: ' || sqlerrm || E'\n'; end;
  raise exception 'ЕТАП 10 (скасовано):%', r;
end $$;
-- Thu Dec 17 15:47:15 EET 2026
-- Thu Dec 17 15:48:43 EET 2026
