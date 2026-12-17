-- Урок 1: ігри з нагородою. Відкочується.
do $$
declare aid uuid; r text := E'\n'; adm text; t text; sid uuid; x jsonb;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token();
  insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  set local role anon;
  sid := ((public.admin_create_student(adm, 'Урок1 Тест', '7А'))->>'id')::uuid;
  t := (public.student_login((public.admin_reset_code(adm, sid))->>'code'))->>'token';
  perform public.admin_set_lesson(adm, 'urok1', true);
  x := public.student_games(t, 'urok1');
  r := r || 'ігри уроку 1: ' || (x->'games')::text || ' відкрито=' || (x->>'lesson_open') || E'\n';
  x := public.student_game(t, 'g1-burger', 3, 1);
  r := r || 'бутерброд 3★: +' || (x->>'xp') || 'xp +' || (x->>'coins') || 'Б' || E'\n';
  perform pg_sleep(3.2);
  x := public.student_game(t, 'g1-robot', 1, 1);
  r := r || 'робот 1★: +' || (x->>'xp') || 'xp +' || (x->>'coins') || 'Б' || E'\n';
  raise exception 'ЕТАП 14 (скасовано):%', r;
end $$;
-- Thu Dec 17 21:43:49 EET 2026
