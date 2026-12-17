-- Модерація уроків. Відкочується.
do $$
declare aid uuid; r text := E'\n'; adm text; t text; sid uuid; x jsonb; c0 integer;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token();
  insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  set local role anon;
  sid := ((public.admin_create_student(adm, 'Модерація Тест', '7'))->>'id')::uuid;
  t := (public.student_login((public.admin_reset_code(adm, sid))->>'code'))->>'token';
  r := r || 'стан: ' || public.lessons_state()::text || E'\n';
  perform public.admin_set_lesson(adm, 'pr17', false);
  r := r || 'закрито: lesson_open=' || (public.student_tasks(t, 'pr17')->>'lesson_open') || E'\n';
  begin perform public.student_task_done(t, 'pr17-1', '{"len":50,"typed":50,"ms":60000}'); r := r || E'ПОМИЛКА: здача в закритий урок\n';
  exception when others then r := r || 'здача: ' || sqlerrm || E'\n'; end;
  begin perform public.student_task_save(t, 'pr17-1', 'x', '{}'); r := r || E'ПОМИЛКА: збереження в закритий урок\n';
  exception when others then r := r || 'збереження: ' || sqlerrm || E'\n'; end;
  perform public.admin_set_lesson(adm, 'pr17', true);
  perform public.admin_save_task(adm, 'pr17-2', 'Визначення понять', 40, 20, false);
  begin perform public.student_task_done(t, 'pr17-2', '{"len":50,"typed":50,"ms":60000}'); r := r || E'ПОМИЛКА: вимкнене завдання\n';
  exception when others then r := r || 'вимкнене: ' || sqlerrm || E'\n'; end;
  x := public.student_task_done(t, 'pr17-1', '{"len":50,"typed":50,"ms":60000,"tries":2}');
  c0 := (x->'me'->>'coins')::integer;
  r := r || 'виконано: coins=' || c0 || E'\n';
  x := (select e from jsonb_array_elements(public.admin_task_log(adm, 'pr17')) e where e->>'student_id' = sid::text);
  r := r || 'журнал: ' || (x->>'task') || ' +' || (x->>'xp') || ' tries=' || (x->'stats'->>'tries') || E'\n';
  x := (select e from jsonb_array_elements(public.admin_lessons(adm)) e where e->>'id' = 'pr17');
  r := r || 'адмінка: open=' || (x->>'open') || ' tasks=' || jsonb_array_length(x->'tasks') || ' t2=' || ((x->'tasks')->1)::text || E'\n';
  perform public.admin_task_revoke(adm, sid, 'pr17-1');
  x := public.student_tasks(t, 'pr17');
  r := r || 'скасовано: coins=' || (x->'me'->>'coins') || ' done=' || (select count(*) from jsonb_array_elements(x->'tasks') e where (e->>'done')::boolean) || E'\n';
  begin perform public.admin_set_lesson(t, 'pr17', false); r := r || E'ПОМИЛКА: учень закрив урок\n';
  exception when others then r := r || 'учень → адмінка: ' || sqlerrm || E'\n'; end;
  raise exception 'ЕТАП 9 (скасовано):%', r;
end $$;
