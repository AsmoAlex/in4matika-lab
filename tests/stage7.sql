-- Завдання: нагорода раз, захист від вставки. Відкочується.
do $$
declare aid uuid; r text := E'\n'; adm text; t text; sid uuid; x jsonb;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token();
  insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  set local role anon;
  sid := ((public.admin_create_student(adm, 'Тест Завдань', '7'))->>'id')::uuid;
  t := (public.student_login((public.admin_reset_code(adm, sid))->>'code'))->>'token';
  x := public.student_tasks(t, 'pr17');
  r := r || 'завдань=' || jsonb_array_length(x->'tasks') || ' xp0=' || (x->'me'->>'xp') || ' coins0=' || (x->'me'->>'coins') || E'\n';
  begin perform public.student_task_done(t, 'pr17-1', '{"len":100,"typed":10,"pastes":0,"ms":20000}'); r := r || E'ПОМИЛКА: вставка пройшла\n';
  exception when others then r := r || 'вставка: ' || sqlerrm || E'\n'; end;
  begin perform public.student_task_done(t, 'pr17-1', '{"len":100,"typed":100,"pastes":0,"ms":1000}'); r := r || E'ПОМИЛКА: надшвидко пройшло\n';
  exception when others then r := r || 'швидко: ' || sqlerrm || E'\n'; end;
  x := public.student_task_done(t, 'pr17-1', '{"len":100,"typed":104,"pastes":0,"ms":60000,"runs":3}');
  r := r || 'ок: awarded=' || (x->>'awarded') || ' +' || (x->>'xp') || 'xp +' || (x->>'coins') || 'Б lvl ' || (x->>'level_before') || '→' || (x->>'level_after') || ' badge=' || (x->>'first_badge') || ' coins=' || (x->'me'->>'coins') || E'\n';
  x := public.student_task_done(t, 'pr17-1', '{"len":100,"typed":104,"pastes":0,"ms":60000}');
  r := r || 'повтор: awarded=' || (x->>'awarded') || ' already=' || (x->>'already') || ' coins=' || (x->'me'->>'coins') || E'\n';
  begin perform public.student_task_done(t, 'pr17-2', '{"len":50,"typed":50,"pastes":0,"ms":60000}'); r := r || E'ПОМИЛКА: без паузи пройшло\n';
  exception when others then r := r || 'пауза: ' || sqlerrm || E'\n'; end;
  r := r || 'done=' || (select count(*) from jsonb_array_elements(public.student_tasks(t, 'pr17')->'tasks') e where (e->>'done')::boolean) || ' журнал=' || jsonb_array_length(public.admin_task_log(adm, 'pr17')) || E'\n';
  begin perform public.admin_task_log(t, 'pr17'); r := r || E'ПОМИЛКА: учень бачить журнал\n';
  exception when others then r := r || 'учень → журнал: ' || sqlerrm || E'\n'; end;
  raise exception 'ЕТАП 7 (скасовано):%', r;
end $$;
-- Thu Dec 17 11:17:48 EET 2026
