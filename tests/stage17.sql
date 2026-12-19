-- Знижки в магазині. Відкочується. (перезапуск після міграції)
do $$
declare aid uuid; r text := E'\n'; adm text; t text; sid uuid; x jsonb; c0 int;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token();
  insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  set local role anon;
  sid := ((public.admin_create_student(adm, 'Знижка Тест', '7А'))->>'id')::uuid;
  perform public.admin_award(adm, array[sid], 0, 500, 'тест');
  t := (public.student_login((public.admin_reset_code(adm, sid))->>'code'))->>'token';
  r := r || 'знижка на 2 товари: ' || public.admin_items_discount(adm, array['costume-frog', 'badge-cat'], 25, now() + interval '2 days') || E'\n';
  x := (select e from jsonb_array_elements(public.shop_list(t)) e where e->>'id' = 'costume-frog');
  r := r || 'жабеня: ціна=' || (x->>'price') || ' стара=' || coalesce(x->>'old_price', '-') || ' -' || coalesce(x->>'sale_pct', '0') || '%' || E'\n';
  c0 := (public.student_me(t)->>'coins')::int;
  x := public.shop_buy(t, 'costume-frog');
  r := r || 'списано: ' || (c0 - (x->>'coins')::int) || E'\n';
  perform public.admin_items_discount(adm, array['badge-cat'], 0);
  x := (select e from jsonb_array_elements(public.shop_list(t)) e where e->>'id' = 'badge-cat');
  r := r || 'знижку прибрано: ціна=' || (x->>'price') || ' стара=' || coalesce(x->>'old_price', '-') || E'\n';
  begin perform public.admin_items_discount(adm, array['badge-cat'], 95); r := r || E'ПОМИЛКА: 95%% прийнято\n';
  exception when others then r := r || '95%: ' || sqlerrm || E'\n'; end;
  raise exception 'ЕТАП 17 (скасовано):%', r;
end $$;
