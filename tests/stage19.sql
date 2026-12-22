-- Етап 19: порядок уроків і зведення без тестових акаунтів. Відкочується.
do $$
declare aid uuid; adm text; sid uuid; r text := E'\n'; tk text; a int; b int; n int;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token();
  insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  r := r || 'уроки: ' || (select string_agg(e->>'title', ' | ') from jsonb_array_elements(public.lessons_state()) e) || E'\n';
  r := r || 'лабораторія закрита: ' || (select not open from public.lessons where id = 'lab1') || E'\n';
  sid := ((public.admin_create_student(adm, 'Стат Тест', '7А'))->>'id')::uuid; select id into tk from public.tasks order by sort limit 1;
  insert into public.task_done (student_id, task_id) values (sid, tk); perform public.admin_award(adm, array[sid], 1, 1, 'ci-19');
  select (t->>'done')::int into a from jsonb_array_elements(public.admin_lessons(adm)) l, jsonb_array_elements(l->'tasks') t where t->>'id' = tk;
  select count(*) into n from jsonb_array_elements(public.admin_ledger(adm)) e where e->>'student_id' = sid::text; r := r || 'звичайний у журналі: ' || (n > 0) || E'\n';
  perform public.admin_set_test(adm, sid, true);
  select (t->>'done')::int into b from jsonb_array_elements(public.admin_lessons(adm)) l, jsonb_array_elements(l->'tasks') t where t->>'id' = tk;
  select count(*) into n from jsonb_array_elements(public.admin_ledger(adm)) e where e->>'student_id' = sid::text; r := r || 'тестовий у журналі: ' || (n > 0) || E'\n';
  select count(*) into n from jsonb_array_elements(public.admin_ledger(adm, sid)) e; r := r || 'історія в картці тестового: ' || (n > 0) || E'\n';
  r := r || 'виконань менше на: ' || (a - b);
  raise exception '%', r;
end $$;
