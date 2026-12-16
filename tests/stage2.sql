-- Магазин і робот. Відкочується.
do $$
declare aid uuid; r text := E'\n'; adm text; t text; sid uuid; me jsonb; sh jsonb;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token();
  insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  set local role anon;
  sid := ((public.admin_create_student(adm, 'Покупець', '7'))->>'id')::uuid;
  t := (public.student_login((public.admin_reset_code(adm, sid))->>'code'))->>'token';
  sh := public.shop_list(t);
  r := r || 'товарів: ' || jsonb_array_length(sh) || E'\n';
  begin perform public.shop_buy(t, 'costume-frog'); r := r || E'ПОМИЛКА: купив без грошей\n';
  exception when others then r := r || 'без грошей: ' || sqlerrm || E'\n'; end;
  perform public.admin_award(adm, array[sid], 0, 150, 'тест');
  me := public.shop_buy(t, 'costume-frog');
  r := r || 'купив жабеня: coins=' || (me->>'coins') || ' items=' || (me->'items')::text || E'\n';
  begin perform public.shop_buy(t, 'costume-frog'); r := r || E'ПОМИЛКА: купив двічі\n';
  exception when others then r := r || 'вдруге: ' || sqlerrm || E'\n'; end;
  begin perform public.shop_buy(t, 'costume-king'); r := r || E'ПОМИЛКА: король на 1 рівні\n';
  exception when others then r := r || 'рівень: ' || sqlerrm || E'\n'; end;
  me := public.student_set_avatar(t, 'orange', 'white', 'black', 'love', 'costume-frog');
  r := r || 'аватар: ' || (me->'avatar')::text || E'\n';
  begin perform public.student_set_avatar(t, 'mint', 'white', 'black', 'love', null); r := r || E'ПОМИЛКА: закритий колір\n';
  exception when others then r := r || 'закритий колір: ' || sqlerrm || E'\n'; end;
  begin perform public.student_set_avatar(t, 'blue', 'white', 'black', 'cool', null); r := r || E'ПОМИЛКА: закрита емоція\n';
  exception when others then r := r || 'закрита емоція: ' || sqlerrm || E'\n'; end;
  begin perform public.student_set_avatar(t, 'blue', 'white', 'black', 'happy', 'costume-king'); r := r || E'ПОМИЛКА: чужий костюм\n';
  exception when others then r := r || 'не куплений костюм: ' || sqlerrm || E'\n'; end;
  r := r || 'подарунок: ' || public.admin_give_item(adm, array[sid], 'costume-king') || E'\n';
  perform public.admin_save_item(adm, 'costume-ninja', null, null, 99, 1, false);
  r := r || 'після вимкнення ніндзя в магазині: ' || jsonb_array_length(public.shop_list(t)) || E'\n';
  perform public.admin_take_item(adm, sid, 'costume-frog');
  me := public.student_me(t);
  r := r || 'забрали жабеня: items=' || (me->'items')::text || ' costume=' || coalesce(me->'avatar'->>'costume', 'null') || E'\n';
  r := r || 'рейтинг має аватар: ' || ((public.leaderboard(t))->0->'avatar' is not null) || E'\n';
  r := r || 'адмінка товарів: ' || jsonb_array_length((public.admin_overview(adm))->'items') || E'\n';
  raise exception 'МАГАЗИН (скасовано):%', r;
end $$;
