-- Ігри в уроках. Відкочується.
do $$
declare aid uuid; r text := E'\n'; adm text; t text; sid uuid; x jsonb;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token();
  insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  set local role anon;
  sid := ((public.admin_create_student(adm, 'Ігри Тест', '7А'))->>'id')::uuid;
  t := (public.student_login((public.admin_reset_code(adm, sid))->>'code'))->>'token';
  r := r || 'стан: ' || public.lessons_state()::text || E'\n';
  begin perform public.student_game(t, 'g3-boxes', 2, 100); r := r || E'ПОМИЛКА: закритий урок дав гру\n';
  exception when others then r := r || 'закрито: ' || sqlerrm || E'\n'; end;
  perform public.admin_set_lesson(adm, 'urok3', true);
  x := public.student_game(t, 'g3-boxes', 2, 100);
  r := r || 'перша гра: +' || (x->>'xp') || 'xp +' || (x->>'coins') || 'Б' || E'\n';
  perform pg_sleep(3.2);
  x := public.student_game(t, 'g3-boxes', 3, 150);
  r := r || '3 зірки: +' || (x->>'xp') || 'xp +' || (x->>'coins') || 'Б' || E'\n';
  perform pg_sleep(3.2);
  x := public.student_game(t, 'g3-boxes', 3, 90);
  r := r || 'повтор: +' || (x->>'xp') || 'xp +' || (x->>'coins') || 'Б' || E'\n';
  x := public.student_games(t, 'urok3');
  r := r || 'стан ігор: ' || ((x->'games')->0)::text || ' всього=' || jsonb_array_length(x->'games') || E'\n';
  r := r || 'pr18 завдань: ' || (select count(*) from jsonb_array_elements(public.admin_lessons(adm)) e, jsonb_array_elements(e->'tasks') tk where e->>'id' = 'pr18') || E'\n';
  raise exception 'ЕТАП 12 (скасовано):%', r;
end $$;
-- Thu Dec 17 19:50:07 EET 2026
