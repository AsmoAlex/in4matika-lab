-- Етап 41: ефекти й запуск з бібліотеки. Відкочується (завершується винятком зі звітом).
do $$
declare aid uuid; adm text; a uuid; ta text; j jsonb; bad integer := 0; r text := E'\n';
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token(); insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  a := ((public.admin_create_student(adm, 'Ефект Тест', 'ЦІ'))->>'id')::uuid; ta := (public.student_login((public.admin_reset_code(adm, a))->>'code'))->>'token';
  update public.students set xp = 5000, coins = 5000 where id = a;
  begin perform public.student_set_effect(ta, 'effect-ci'); exception when others then bad := bad + 1; end;
  perform public.admin_launch_item(adm, 'effect', 'effect-ci', 'Тест', 'опис', 100, 1, 'rare', false);
  r := r || '1 вимкнений товар не в магазині: ' || (not exists (select 1 from jsonb_array_elements(public.shop_list(ta)) x where x->>'id' = 'effect-ci')) || E'\n';
  update public.items set active = true where id = 'effect-ci'; perform public.shop_buy(ta, 'effect-ci');
  j := public.student_set_effect(ta, 'effect-ci');
  r := r || '2 куплено й увімкнено: ' || (j->'avatar'->>'effect' = 'effect-ci') || E'\n';
  perform public.student_set_avatar(ta, 'blue', 'lime', 'white', 'happy', null);
  r := r || '3 зміна кольорів не знімає: ' || ((select avatar->>'effect' from public.students where id = a) = 'effect-ci') || E'\n';
  perform public.student_set_effect(ta, null);
  r := r || '4 вимикається: ' || (select not avatar ? 'effect' from public.students where id = a) || E'\n';
  perform public.student_set_effect(ta, 'effect-ci'); perform public.admin_take_item(adm, a, 'effect-ci');
  r := r || '5 забрали — знято: ' || (select not avatar ? 'effect' from public.students where id = a) || E'\n';
  perform public.admin_launch_item(adm, 'bg', 'bg-ci', 'Фон', '', 100, 1, 'epic', true); perform public.shop_buy(ta, 'bg-ci');
  r := r || '6 фон: ' || (public.student_set_bg(ta, 'bg-ci')->'avatar'->>'bg' = 'bg-ci') || E'\n';
  perform public.admin_launch_badge(adm, 'ci-badge', 'Бейдж ЦІ', 'опис', 90, 2, 'rare', true);
  r := r || '7 бейдж у магазині: ' || exists (select 1 from jsonb_array_elements(public.shop_list(ta)) x where x->>'badge_id' = 'ci-badge' and x->>'art' = 'ci-badge' and x->>'price' = '90') || E'\n';
  perform public.admin_launch_badge(adm, 'ci-badge2', 'Бейдж ЦІ 2', '', 90, 2, 'rare', false);
  r := r || '8 бейдж без магазину: ' || (not exists (select 1 from public.items where badge_id = 'ci-badge2')) || E'\n';
  begin perform public.admin_launch_item(adm, 'bg', 'effect-x1', 'x', '', 1, 1, 'rare', true); exception when others then bad := bad + 1; end;
  begin perform public.admin_launch_item(adm, null, 'effect-x1', 'x', '', 1, 1, 'rare', true); exception when others then bad := bad + 1; end;
  begin perform public.admin_launch_item(adm, 'bg', 'bg-ci', 'x', '', 1, 1, 'rare', true); exception when others then bad := bad + 1; end;
  begin perform public.admin_launch_item(ta, 'bg', 'bg-ci3', 'x', '', 1, 1, 'rare', true); exception when others then bad := bad + 1; end;
  begin perform public.admin_launch_badge(ta, 'ci-badge3', 'xx', '', 1, 1, 'rare', true); exception when others then bad := bad + 1; end;
  r := r || '9 відмови: ' || (bad = 6) || E'\n';
  raise exception 'ЕТАП 41 (скасовано):%', r;
end $$;
