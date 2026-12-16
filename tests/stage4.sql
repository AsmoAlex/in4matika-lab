-- Фони. Відкочується.
do $$
declare aid uuid; r text := E'\n'; adm text; t text; sid uuid; me jsonb;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token();
  insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  set local role anon;
  sid := ((public.admin_create_student(adm, 'Фон Тест', '7'))->>'id')::uuid;
  t := (public.student_login((public.admin_reset_code(adm, sid))->>'code'))->>'token';
  perform public.student_set_nickname(t, 'BGtest');
  begin perform public.student_set_bg(t, 'bg-winter'); r := r || E'ПОМИЛКА: чужий фон\n';
  exception when others then r := r || 'некуплений фон: ' || sqlerrm || E'\n'; end;
  perform public.admin_award(adm, array[sid], 0, 500, 'тест');
  me := public.shop_buy(t, 'bg-winter');
  r := r || 'купив фон, coins=' || (me->>'coins') || ' items=' || (me->'items')::text || E'\n';
  me := public.student_set_bg(t, 'bg-winter');
  r := r || 'фон: ' || coalesce(me->'avatar'->>'bg', 'null') || E'\n';
  me := public.student_set_avatar(t, 'orange', 'lime', 'white', 'happy', null);
  r := r || 'після зміни кольорів фон лишився: ' || coalesce(me->'avatar'->>'bg', 'null') || E'\n';
  begin perform public.student_set_avatar(t, 'blue', 'lime', 'white', 'happy', 'bg-winter'); r := r || E'ПОМИЛКА: фон як костюм\n';
  exception when others then r := r || 'фон як костюм: ' || sqlerrm || E'\n'; end;
  r := r || 'рейтинг bg: ' || coalesce((select e->'avatar'->>'bg' from jsonb_array_elements(public.leaderboard(t)) e where e->>'nickname' = 'BGtest'), 'null') || E'\n';
  me := public.student_set_bg(t, null);
  r := r || 'знято: ' || coalesce(me->'avatar'->>'bg', 'null') || E'\n';
  r := r || 'фонів у магазині: ' || (select count(*) from jsonb_array_elements(public.shop_list(t)) e where e->>'kind' = 'bg') || E'\n';
  raise exception 'ЕТАП 4 (скасовано):%', r;
end $$;
-- Wed Dec 16 17:05:38 EET 2026
