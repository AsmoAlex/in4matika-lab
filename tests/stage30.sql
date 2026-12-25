-- Етап 30: код учнів для вчителя. Відкочується. Справжніх даних у журнал не виводимо.
do $$
declare aid uuid; adm text; a uuid; ta text; r text := E'\n'; j jsonb;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token(); insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  a := ((public.admin_create_student(adm, 'Код Тест', 'ЦІ'))->>'id')::uuid; ta := (public.student_login((public.admin_reset_code(adm, a))->>'code'))->>'token';
  insert into public.task_drafts (student_id, task_id, code) values (a, 'pr17-6', 'print(1)');
  set local role anon;
  select x into j from jsonb_array_elements(public.admin_task_codes(adm, 'pr17-6')) x where x->>'student' = 'Код Тест';
  r := r || '1 учитель бачить код: ' || coalesce((j->>'code' = 'print(1)' and j->>'done' = 'false')::text, 'false') || E'\n';
  begin perform public.admin_task_codes(ta, 'pr17-6'); r := r || E'2 ПОМИЛКА: учень читає\n'; exception when others then r := r || E'2 учень не читає: true\n'; end;
  begin perform public.admin_task_codes(null, 'pr17-6'); r := r || E'3 ПОМИЛКА: без входу\n'; exception when others then r := r || E'3 без входу закрито: true\n'; end;
  raise exception '%', r;
end $$;
