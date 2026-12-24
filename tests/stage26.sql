-- Етап 26: покупки в аналітиці. Відкочується.
do $$
declare aid uuid; adm text; sid uuid; t text; r text := E'\n'; j jsonb; b text; c text;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token(); insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  sid := ((public.admin_create_student(adm, 'Покупець Тест', '7А'))->>'id')::uuid; t := (public.student_login((public.admin_reset_code(adm, sid))->>'code'))->>'token';
  update public.students set coins = 99999, xp = 99999 where id = sid;
  select id into b from public.items where kind = 'badge' and active order by price limit 1; select id into c from public.items where kind = 'costume' and active order by price limit 1;
  perform public.shop_buy(t, b); perform public.shop_buy(t, c); perform public.admin_take_item(adm, sid, c); update public.items set active = false where id = c;
  select jsonb_agg(e) into j from jsonb_array_elements(public.admin_purchases(adm)) e where e->>'sid' = sid::text;
  r := r || '1 обидві покупки: ' || (jsonb_array_length(j) = 2) || ', бейдж: ' || (j @> jsonb_build_array(jsonb_build_object('item', b, 'kind', 'badge'))) || ', забраний і знятий костюм: ' || (j @> jsonb_build_array(jsonb_build_object('item', c, 'active', false))) || E'\n';
  update public.students set test_account = true where id = sid;
  r := r || '2 тестового немає: ' || (not exists (select 1 from jsonb_array_elements(public.admin_purchases(adm)) e where e->>'sid' = sid::text)) || E'\n';
  r := r || '3 разом покупок: ' || jsonb_array_length(public.admin_purchases(adm)) || ', з них бейджів ' || (select count(*) from jsonb_array_elements(public.admin_purchases(adm)) e where e->>'kind' = 'badge')
    || ', речей ' || (select count(*) from jsonb_array_elements(public.admin_purchases(adm)) e where e->>'kind' <> 'badge') || ', без товару ' || (select count(*) from jsonb_array_elements(public.admin_purchases(adm)) e where e->>'item' is null) || E'\n';
  begin perform public.admin_purchases(t); r := r || '4 ПОМИЛКА: учень бачить'; exception when others then r := r || '4 учень не бачить: true'; end;
  raise exception '%', r;
end $$;
