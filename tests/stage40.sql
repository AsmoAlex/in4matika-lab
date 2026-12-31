-- Етап 40: відповіді на проблеми. Відкочується (завершується винятком зі звітом).
do $$
declare aid uuid; adm text; a uuid; b uuid; ta text; tb text; pid uuid; j jsonb; k jsonb; m bigint; r text := E'\n';
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token(); insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  a := ((public.admin_create_student(adm, 'Чат Тест', 'ЦІ'))->>'id')::uuid; ta := (public.student_login((public.admin_reset_code(adm, a))->>'code'))->>'token';
  b := ((public.admin_create_student(adm, 'Інший Чат', 'ЦІ'))->>'id')::uuid; tb := (public.student_login((public.admin_reset_code(adm, b))->>'code'))->>'token';
  perform public.student_problem(ta, 'ci-item', 'Завдання 1', 'urok-01.html', 5, '["помилка"]', 'print(1', '', 'не виходить', true);
  select id into pid from public.problem_reports where student_id = a;
  perform public.admin_chat_reply(adm, null, ' Закрий дужку ', E'  print(1)\n\n', pid);
  j := public.student_chat(ta);
  r := r || '1 чекає на учня: ' || (j->>'unread' = '1') || ', текст ' || (j->'messages'->0->>'body' = 'Закрий дужку') || ', код з відступом ' || (j->'messages'->0->>'code' = '  print(1)') || ', завдання ' || (j->'messages'->0->>'about' = 'Завдання 1' and j->'messages'->0->>'page' = 'urok-01.html') || E'\n';
  r := r || '2 інший не бачить: ' || (public.student_chat(tb) is null) || E'\n';
  select x into k from jsonb_array_elements(public.admin_problems(adm)) x where x->>'id' = pid::text;
  r := r || '3 у проблемі видно відповідь: ' || (jsonb_array_length(k->'replies') = 1 and k->'replies'->0->>'seen' = 'false') || ', статус прочитано ' || (k->>'status' = 'read') || E'\n';
  m := (j->'messages'->0->>'id')::bigint; perform public.student_chat(ta, (j->>'chat')::uuid, m, true);
  select x into k from jsonb_array_elements(public.admin_problems(adm)) x where x->>'id' = pid::text;
  r := r || '4 після перегляду прочитано: ' || (k->'replies'->0->>'seen') || E'\n';
  perform public.admin_chat_reply(adm, b, '', 'x = 1');
  r := r || '5 лише код: ' || (public.student_chat(tb)->'messages'->0->>'body') || E'\n';
  begin perform public.admin_chat_reply(adm, b, ' ', E' \n'); r := r || E'6 ПОМИЛКА порожнє\n'; exception when others then r := r || E'6 порожнє не йде: true\n'; end;
  begin perform public.admin_chat_reply(adm, b, 'x', repeat('x', 2001)); r := r || E'7 ПОМИЛКА довге\n'; exception when others then r := r || E'7 довгий код не йде: true\n'; end;
  begin perform public.admin_chat_reply(ta, b, 'x'); r := r || E'8 ПОМИЛКА: учень пише за вчителя\n'; exception when others then r := r || E'8 учень не може: true\n'; end;
  delete from public.problem_reports where id = pid;
  r := r || '9 запис видалено, лист лишився: ' || (jsonb_array_length(public.student_chat(ta)->'messages') = 1) || E'\n';
  raise exception 'ЕТАП 40 (скасовано):%', r;
end $$;
