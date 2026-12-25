-- Етап 29: вручення бейджа скринею. Відкочується.
do $$
declare aid uuid; adm text; a uuid; b uuid; ta text; tb text; r text := E'\n'; j jsonb; bid text; n integer; k integer;
begin
  select count(*), count(distinct student_id) into n, k from public.student_badges where gift;
  r := r || '0 вручень у базі: ' || n || ', учнів: ' || k || E'\n';
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token(); insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  a := ((public.admin_create_student(adm, 'Бейдж Тест', 'ЦІ'))->>'id')::uuid; ta := (public.student_login((public.admin_reset_code(adm, a))->>'code'))->>'token';
  b := ((public.admin_create_student(adm, 'Інший Тест', 'ЦІ'))->>'id')::uuid; tb := (public.student_login((public.admin_reset_code(adm, b))->>'code'))->>'token';
  select id into bid from public.badges where id = 'col-cat';
  set local role anon;
  r := r || '1 бейдж за перший вхід не вручення: ' || (public.student_gifts(ta) = '[]' and public.student_brief(ta)->>'gifts' = '0') || E'\n';
  perform public.admin_give_badge(adm, array[a], bid, ' За допомогу ');
  j := public.student_gifts(ta);
  r := r || '2 вручення з коментарем: ' || (jsonb_array_length(j) = 1 and j->0->>'reason' = 'За допомогу' and j->0->>'badge_id' = bid and public.student_brief(ta)->>'gifts' = '1') || E'\n';
  r := r || '3 інший учень його не бачить: ' || (public.student_gifts(tb) = '[]') || E'\n';
  perform public.student_gift_seen(tb, bid);
  r := r || '4 інший учень його не гасить: ' || (jsonb_array_length(public.student_gifts(ta)) = 1) || E'\n';
  perform public.student_gift_seen(ta, bid);
  r := r || '5 після відкриття більше не показуємо: ' || (public.student_gifts(ta) = '[]' and public.student_brief(ta)->>'gifts' = '0' and public.student_me(ta)->'badges' @> jsonb_build_array(jsonb_build_object('id', bid))) || E'\n';
  r := r || '6 повторна видача нічого не робить: ' || (public.admin_give_badge(adm, array[a], bid, 'ще') = 0 and public.student_gifts(ta) = '[]') || E'\n';
  perform public.admin_take_badge(adm, a, bid); perform public.admin_give_item(adm, array[a], 'badge-cat');
  j := public.student_gifts(ta);
  r := r || '7 подарований товар-бейдж теж скринею, без службового тексту: ' || (jsonb_array_length(j) = 1 and j->0->>'reason' is null) || E'\n';
  begin perform public.student_gifts('x'); r := r || E'8 ПОМИЛКА: без входу\n'; exception when others then r := r || E'8 без входу закрито: true\n'; end;
  raise exception '%', r;
end $$;
