-- Бейджі в магазині. Відкочується.
do $$
declare aid uuid; r text := E'\n'; adm text; t text; sid uuid; bid text; x jsonb; n int;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token();
  insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  set local role anon;
  sid := ((public.admin_create_student(adm, 'Магазин Тест', '7А'))->>'id')::uuid;
  perform public.admin_award(adm, array[sid], 0, 500, 'тест');
  t := (public.student_login((public.admin_reset_code(adm, sid))->>'code'))->>'token';
  bid := public.admin_save_badge_v2(adm, null, 'Тест-магазин', '⭐', 'опис', 'blue', '{"shape":"hex","c1":"#3a5ff0","content":"emoji","emoji":"⭐"}'::jsonb);
  n := public.admin_badges_to_shop(adm, array[bid], true, 70, 1, 'rare');
  x := (select e from jsonb_array_elements(public.shop_list(t)) e where e->>'badge_id' = bid);
  r := r || 'у магазині: ' || coalesce(x->>'name', 'немає') || ' ціна=' || coalesce(x->>'price', '-') || ' art=' || coalesce(x->>'art', '-') || E'\n';
  perform public.admin_save_badge_v2(adm, bid, 'Нова назва', '⭐', 'опис', 'blue', '{"shape":"hex","c1":"#3a5ff0"}'::jsonb);
  x := (select e from jsonb_array_elements(public.shop_list(t)) e where e->>'badge_id' = bid);
  r := r || 'після перейменування: ' || coalesce(x->>'name', 'немає') || E'\n';
  x := public.shop_buy(t, x->>'id');
  r := r || 'купив: coins=' || (x->>'coins') || ' має бейдж=' || (x->'badges' @> jsonb_build_array(jsonb_build_object('id', bid)))::text || E'\n';
  perform public.admin_badges_to_shop(adm, array[bid], false);
  r := r || 'знято з продажу, у магазині: ' || (select count(*) from jsonb_array_elements(public.shop_list(t)) e where e->>'badge_id' = bid)
         || ', у учня лишився=' || (public.student_me(t)->'badges' @> jsonb_build_array(jsonb_build_object('id', bid)))::text || E'\n';
  raise exception 'ЕТАП 16 (скасовано):%', r;
end $$;
