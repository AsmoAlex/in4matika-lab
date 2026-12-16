-- QR, вітрина, бейджі в магазині. Відкочується.
do $$
declare aid uuid; r text := E'\n'; adm text; t text; t2 text; sid uuid; me jsonb; q jsonb;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token();
  insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  set local role anon;
  sid := ((public.admin_create_student(adm, 'QR Тест', '7'))->>'id')::uuid;
  t := (public.student_login((public.admin_reset_code(adm, sid))->>'code'))->>'token';
  perform public.student_set_nickname(t, 'QRtest');
  q := public.student_qr_link(t);
  r := r || 'qr код довжиною ' || length(q->>'code') || E'\n';
  t2 := (public.student_login_link(q->>'code'))->>'token';
  r := r || 'телефон увійшов: ' || ((public.student_me(t2))->>'nickname') || E'\n';
  begin perform public.student_login_link(q->>'code'); r := r || E'ПОМИЛКА: QR використано двічі\n';
  exception when others then r := r || 'повторний QR: ' || sqlerrm || E'\n'; end;
  me := public.student_me(t);
  r := r || 'бейджі: ' || (select string_agg((e->>'name') || '/' || (e->>'tier') || '/' || coalesce(e->>'art','-'), ', ') from jsonb_array_elements(me->'badges') e) || ' rank=' || coalesce(me->>'rank','null') || E'\n';
  perform public.admin_award(adm, array[sid], 0, 300, 'тест');
  me := public.shop_buy(t, 'badge-cat');
  r := r || 'купив бейдж: ' || jsonb_array_length(me->'badges') || ' бейджі, coins=' || (me->>'coins') || E'\n';
  begin perform public.shop_buy(t, 'badge-cat'); r := r || E'ПОМИЛКА: бейдж двічі\n';
  exception when others then r := r || 'бейдж вдруге: ' || sqlerrm || E'\n'; end;
  me := public.student_set_showcase(t, array['col-cat', 'first-login']);
  r := r || 'вітрина: ' || (me->'showcase')::text || E'\n';
  begin perform public.student_set_showcase(t, array['grade-12']); r := r || E'ПОМИЛКА: чужий бейдж на вітрині\n';
  exception when others then r := r || 'чужий бейдж: ' || sqlerrm || E'\n'; end;
  r := r || 'подарунок бейджа: ' || public.admin_give_item(adm, array[sid], 'badge-dragon') || E'\n';
  r := r || 'подарунок костюма wizard: ' || public.admin_give_item(adm, array[sid], 'costume-wizard') || E'\n';
  me := public.student_set_avatar(t, 'blue', 'lime', 'white', 'happy', 'costume-wizard');
  r := r || 'одягнув мага: ' || (me->'avatar'->>'costume') || E'\n';
  r := r || 'товарів у магазині: ' || jsonb_array_length(public.shop_list(t)) || E'\n';
  r := r || 'рейтинг showcase: ' || ((public.leaderboard(t)) -> 0 -> 'showcase')::text || E'\n';
  raise exception 'ЕТАП 3 (скасовано):%', r;
end $$;
-- Wed Dec 16 16:16:06 EET 2026
