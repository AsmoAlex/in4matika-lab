-- Етап 22: повідомлення про проблеми. Відкочується.
do $$
declare aid uuid; adm text; sid uuid; t text; r text := E'\n'; j jsonb; n0 int;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token(); insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  sid := ((public.admin_create_student(adm, 'Проблема Тест', '7А'))->>'id')::uuid; t := (public.student_login((public.admin_reset_code(adm, sid))->>'code'))->>'token';
  n0 := (public.admin_problems_new(adm)->>'n')::int;
  perform public.student_problem(t, 'hw17-2', 'ДЗ 2', 'praktychna-17.html#t-hw17-2', 5, '["e1","e2"]', 'print(1)', 'phone:iOS');
  r := r || '1 журнал без сповіщення: ' || ((public.admin_problems_new(adm)->>'n')::int = n0) || E'\n';
  perform public.student_problem(t, 'hw17-2', 'ДЗ 2', 'javascript:alert(1)', 7, '["e3"]', 'print(2)', 'phone:iOS', 'не виходить', true);
  select x into j from jsonb_array_elements(public.admin_problems(adm)) x where x->>'student_id' = sid::text;
  r := r || '2 сповіщення: ' || ((public.admin_problems_new(adm)->>'n')::int = n0 + 1) || ', той самий запис: ' || (select count(*) = 1 from public.problem_reports where student_id = sid)
    || ', коментар ' || (j->>'comment' = 'не виходить') || ', спроб ' || (j->>'fails') || ', чужу адресу відкинуто ' || (j->>'page' = '') || E'\n';
  begin perform public.student_problem(t, 'hw17-2', '', '', 8, '[]', '', '', 'ще', true); r := r || '3 ПОМИЛКА: немає паузи' || E'\n'; exception when others then r := r || '3 пауза між повідомленнями: true' || E'\n'; end;
  perform public.student_problem_solved(t, 'hw17-2');
  r := r || '4 вийшло згодом: ' || (select solved_at is not null from public.problem_reports where student_id = sid) || E'\n';
  perform public.admin_problem_set(adm, (j->>'id')::uuid, 'done');
  perform public.student_problem(t, 'hw17-2', 'ДЗ 2', '', 5, '[]', '', '');
  r := r || '5 після «Вирішено» новий запис: ' || (select count(*) = 2 from public.problem_reports where student_id = sid) || E'\n';
  begin perform public.admin_problems(t); r := r || '6 ПОМИЛКА: учень бачить журнал' || E'\n'; exception when others then r := r || '6 учень не бачить журналу: true' || E'\n'; end;
  begin set local role anon; perform 1 from public.problem_reports; reset role; r := r || '7 ПОМИЛКА: таблиця відкрита'; exception when others then reset role; r := r || '7 таблиця закрита: true'; end;
  raise exception '%', r;
end $$;
