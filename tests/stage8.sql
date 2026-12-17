-- Чернетки завдань. Відкочується.
do $$
declare aid uuid; r text := E'\n'; adm text; t text; t2 text; sid uuid; sid2 uuid; x jsonb;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token();
  insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  set local role anon;
  sid := ((public.admin_create_student(adm, 'Чернетка Один', '7'))->>'id')::uuid;
  sid2 := ((public.admin_create_student(adm, 'Чернетка Два', '7'))->>'id')::uuid;
  t := (public.student_login((public.admin_reset_code(adm, sid))->>'code'))->>'token';
  t2 := (public.student_login((public.admin_reset_code(adm, sid2))->>'code'))->>'token';
  perform public.student_task_save(t, 'pr17-4a', E'a = 5\nb = 7', '{"typed":9,"ms":4000,"runs":0,"evil":1}');
  perform public.student_task_save(t, 'pr17-4a', E'a = 5\nb = 7\nc = 6', '{"typed":14,"ms":6000}');
  x := (select e from jsonb_array_elements(public.student_tasks(t, 'pr17')->'tasks') e where e->>'id' = 'pr17-4a');
  r := r || 'свій: code=' || replace(x->>'code', E'\n', '/') || ' stats=' || (x->'stats')::text || ' saved=' || ((x->>'saved_at') is not null) || E'\n';
  x := (select e from jsonb_array_elements(public.student_tasks(t2, 'pr17')->'tasks') e where e->>'id' = 'pr17-4a');
  r := r || 'інший учень бачить: code=' || coalesce(x->>'code', 'null') || E'\n';
  begin perform public.student_task_save('bad', 'pr17-4a', 'x', '{}'); r := r || E'ПОМИЛКА: без входу збереглось\n';
  exception when others then r := r || 'без входу: ' || sqlerrm || E'\n'; end;
  begin perform public.student_task_save(t, 'nope', 'x', '{}'); r := r || E'ПОМИЛКА: чуже завдання\n';
  exception when others then r := r || 'неіснуюче: ' || sqlerrm || E'\n'; end;
  raise exception 'ЕТАП 8 (скасовано):%', r;
end $$;
