-- Етап 23: бібліотека «В розробці». Відкочується.
do $$
declare aid uuid; adm text; sid uuid; t text; r text := E'\n'; me jsonb;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token(); insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  sid := ((public.admin_create_student(adm, 'Дроп Тест', '7А'))->>'id')::uuid; t := (public.student_login((public.admin_reset_code(adm, sid))->>'code'))->>'token';
  delete from public.emotion_drops where id = 'xd'; delete from public.items where id = 'costume-ci-test';
  begin perform public.student_set_avatar(t, 'blue', 'lime', 'white', 'xd', null); r := r || '1 ПОМИЛКА: незапущена емоція' || E'\n'; exception when others then r := r || '1 незапущену не дає: true' || E'\n'; end;
  perform public.admin_launch_emotion(adm, 'xd', 'Ржу', 1, true);
  me := public.student_set_avatar(t, 'blue', 'lime', 'white', 'xd', null);
  r := r || '2 запущену дає: ' || (me->'avatar'->>'emotion' = 'xd') || ', у списку: ' || (public.emotions_live() @> '[{"id":"xd"}]') || E'\n';
  perform public.admin_launch_emotion(adm, 'xd', 'Ржу', 9, true);
  begin perform public.student_set_avatar(t, 'blue', 'lime', 'white', 'xd', null); r := r || '3 ПОМИЛКА: рівень' || E'\n'; exception when others then r := r || '3 рівень перевіряється: true' || E'\n'; end;
  perform public.admin_launch_emotion(adm, 'xd', 'Ржу', 1, false);
  r := r || '4 сховали: ' || (not public.emotions_live() @> '[{"id":"xd"}]') || ', робот: ' || ((public.student_me(t))->'avatar'->>'emotion') || E'\n';
  perform public.admin_launch_costume(adm, 'costume-ci-test', 'Тест', 'о', 100, 1, 'rare', true);
  r := r || '5 костюм у магазині: ' || (exists (select 1 from jsonb_array_elements(public.shop_list(t)::jsonb) e where e->>'id' = 'costume-ci-test')) || E'\n';
  begin perform public.admin_launch_costume(adm, 'costume-ci-test', 'Тест', 'о', 1, 1, 'rare', true); r := r || '6 ПОМИЛКА: двічі' || E'\n'; exception when others then r := r || '6 двічі не запускається: true' || E'\n'; end;
  begin perform public.admin_launch_costume(t, 'costume-ci-x', 'Тест', 'о', 1, 1, 'rare', true); r := r || '7 ПОМИЛКА: учень запустив' || E'\n'; exception when others then r := r || '7 учень не може запускати: true' || E'\n'; end;
  begin set local role anon; perform 1 from public.emotion_drops; reset role; r := r || '8 ПОМИЛКА: таблиця відкрита'; exception when others then reset role; r := r || '8 таблиця закрита: true'; end;
  raise exception '%', r;
end $$;
