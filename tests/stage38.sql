-- картки улюбленців: правки, обмеження, порядок, доступ (відкочується)
begin;
create temp table r(k text, v text);
do $$
declare aid uuid; adm text; c jsonb; bad int := 0;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token(); insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  delete from public.pet_cards;
  perform public.admin_save_pet(adm, 'smile', '{"name":"  Смайл ","rarity":"rare","bg":"#FFAA00","text":"т","phrases":["а",""," б "],"size":9,"turn":-25,"on":false}');
  c := public.admin_pets(adm)->0->'card';
  insert into r values ('збережено', (c->>'name' = 'Смайл' and c->>'bg' = '#ffaa00' and c->'phrases' = '["а","б"]' and (c->>'size')::numeric = 1.4 and c->>'on' = 'false')::text);
  perform public.admin_order_pets(adm, array['b', 'smile', 'kotost']);
  insert into r values ('порядок', (select (string_agg(x->>'id', ',') = 'b,smile,kotost')::text from jsonb_array_elements(public.admin_pets(adm)) x));
  perform public.admin_save_pet(adm, 'smile', null);
  insert into r values ('скидання', (select (card is null and sort = 2)::text from public.pet_cards where id = 'smile'));
  begin perform public.admin_save_pet(adm, 'smile', '{"name":"x","rarity":"rare","bg":"red"}'); exception when others then bad := bad + 1; end;
  begin perform public.admin_save_pet(adm, 'smile', '{"name":" ","rarity":"rare","bg":"#ffffff"}'); exception when others then bad := bad + 1; end;
  begin perform public.admin_pets('no'); exception when others then bad := bad + 1; end;
  insert into r values ('відмови', (bad = 3)::text);
  insert into r values ('таблиця закрита', (not has_table_privilege('anon', 'public.pet_cards', 'select'))::text);
end $$;
select * from r;
rollback;
