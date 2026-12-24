-- Етап 25: аналітика завдань та ігор. Відкочується.
do $$
declare aid uuid; adm text; sid uuid; tst uuid; t text; t2 text; r text := E'\n'; j jsonb; x jsonb;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token(); insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  update public.lessons set open = true where id = 'urok3';
  sid := ((public.admin_create_student(adm, 'Облік Тест', '7А'))->>'id')::uuid; t := (public.student_login((public.admin_reset_code(adm, sid))->>'code'))->>'token';
  tst := ((public.admin_create_student(adm, 'Облік Службовий', '7А'))->>'id')::uuid; t2 := (public.student_login((public.admin_reset_code(adm, tst))->>'code'))->>'token';
  update public.students set test_account = true where id = tst;
  set local role anon;
  perform public.student_item(t, 'g3-pizza', 1, 0, 0); perform public.student_item(t, 'g3-pizza', 0, 6, 200); perform public.student_item(t, 'g3-pizza', 0, 99999, -5);
  perform public.student_item(t, 'нема-такої', 1, 0, 0); perform public.student_item('чужий', 'g3-pizza', 1, 1, 1); perform public.student_item(t2, 'g3-pizza', 1, 0, 0);
  perform public.student_item(t, 'g3-quiz', 1, 2, 60); perform public.student_game(t, 'g3-quiz', 2, 5); reset role; update public.game_results set first_at = now() - interval '1 minute' where student_id = sid; set local role anon; perform public.student_item(t, 'g3-quiz', 1, 7, 30);
  perform public.student_task_save(t, 'pr17-1', 'print(1)', '{"typed":8,"ms":60000,"runs":4}');
  perform public.student_ping(t, 'lesson', 'urok3', 5, 'desktop:Windows');
  j := public.admin_items(adm);
  select e into x from jsonb_array_elements(j->'rows') e where e->>'s' = sid::text and e->>'i' = 'g3-pizza';
  r := r || '1 почата гра: ' || ((x->>'tr')::boolean and x->>'done' is null and x->>'fails' = '106' and x->>'secs' = '200') || E'\n';
  select e into x from jsonb_array_elements(j->'rows') e where e->>'s' = sid::text and e->>'i' = 'g3-quiz';
  r := r || '2 пройдена, невдачі після успіху не рахуються: ' || (x->>'done' is not null and x->>'fails' = '2' and x->>'secs' = '90' and x->>'stars' = '2') || E'\n';
  select e into x from jsonb_array_elements(j->'rows') e where e->>'s' = sid::text and e->>'i' = 'pr17-1';
  r := r || '3 чернетка = почате завдання: ' || (x->>'done' is null and x->>'runs' = '4' and x->>'ms' = '60000') || E'\n';
  r := r || '4 тестового немає: ' || (not exists (select 1 from jsonb_array_elements(j->'rows') e where e->>'s' = tst::text)) || ', вигаданого немає: ' || (not exists (select 1 from jsonb_array_elements(j->'rows') e where e->>'i' = 'нема-такої')) || E'\n';
  r := r || '5 завдань та ігор у списку: ' || jsonb_array_length(j->'items') || ', відкрив урок: ' || (j->'opened' @> jsonb_build_array(jsonb_build_object('s', sid, 'l', 'urok3'))) || E'\n';
  r := r || '6 торішній період порожній: ' || (jsonb_array_length(public.admin_items(adm, '2025-01-01', '2025-01-02')->'rows') = 0) || E'\n';
  begin perform public.admin_items(t); r := r || '7 ПОМИЛКА: учень бачить аналітику' || E'\n'; exception when others then r := r || '7 учень не бачить аналітики: true' || E'\n'; end;
  begin perform 1 from public.item_stats; r := r || '8 ПОМИЛКА: таблиця відкрита'; exception when others then r := r || '8 таблиця закрита: true'; end;
  raise exception '%', r;
end $$;
