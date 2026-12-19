-- ============================================================
-- in4 lab · Етап 17: знижки в магазині.
-- items.discount_pct (0–90 %) і необов'язковий кінець акції discount_until.
-- shop_list віддає вже знижену ціну в 'price' (стара — в 'old_price'),
-- shop_buy списує знижену ціну.
-- ============================================================
alter table public.items add column if not exists discount_pct integer not null default 0
  check (discount_pct between 0 and 90);
alter table public.items add column if not exists discount_until timestamptz;

create or replace function public._sale_on(it public.items) returns boolean
language sql stable
as $$ select it.discount_pct > 0 and (it.discount_until is null or it.discount_until > now()) $$;

create or replace function public._price(it public.items) returns integer
language sql stable
as $$ select case when public._sale_on(it) then greatest(0, round(it.price * (100 - it.discount_pct) / 100.0)::integer) else it.price end $$;

create or replace function public.shop_list(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students;
begin
  s := public._student_from(p_token);
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', i.id, 'kind', i.kind, 'name', i.name, 'description', i.description, 'price', public._price(i),
      'min_level', i.min_level, 'rarity', i.rarity, 'badge_id', i.badge_id,
      'art', (select b.art from public.badges b where b.id = i.badge_id),
      'owned', public._owns(s.id, i)
    ) || case when public._sale_on(i) then jsonb_build_object('old_price', i.price, 'sale_pct', i.discount_pct, 'sale_until', i.discount_until) else '{}'::jsonb end
    order by i.kind desc, i.sort, i.price)
    from public.items i where i.active), '[]'::jsonb);
end $$;

create or replace function public.shop_buy(p_token text, p_item text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students; it public.items; pr integer;
begin
  s := public._student_from(p_token);
  select * into it from public.items where id = p_item and active;
  if not found then raise exception 'Цього товару вже немає в магазині.' using errcode = 'P0001'; end if;
  if public._owns(s.id, it) then raise exception 'У тебе вже є «%».', it.name using errcode = 'P0001'; end if;
  if public.level_of(s.xp) < it.min_level then
    raise exception '«%» відкривається з % рівня.', it.name, it.min_level using errcode = 'P0001';
  end if;
  pr := public._price(it);
  select * into s from public.students where id = s.id for update;
  if s.coins < pr then
    raise exception 'Не вистачає Байтсів: потрібно %, у тебе %.', pr, s.coins using errcode = 'P0001';
  end if;
  perform public._award(s.id, 0, -pr, 'Покупка «' || it.name || '»'
    || case when public._sale_on(it) then ' (знижка ' || it.discount_pct || '%)' else '' end, 'shop');
  if it.kind = 'badge' then
    insert into public.student_badges (student_id, badge_id, reason) values (s.id, it.badge_id, 'Куплено в магазині');
  else
    insert into public.student_items (student_id, item_id, source) values (s.id, it.id, 'shop');
  end if;
  return public.student_me(p_token);
end $$;

-- знижка на один чи кілька товарів; p_pct = 0 — прибрати знижку
create or replace function public.admin_items_discount(p_token text, p_items text[], p_pct integer, p_until timestamptz default null) returns integer
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare n integer;
begin
  perform public._admin_from(p_token);
  if p_pct is null or p_pct < 0 or p_pct > 90 then
    raise exception 'Знижка має бути від 0 до 90%%.' using errcode = 'P0001';
  end if;
  if p_pct > 0 and p_until is not null and p_until <= now() then
    raise exception 'Дата завершення знижки вже минула.' using errcode = 'P0001';
  end if;
  update public.items set discount_pct = p_pct, discount_until = case when p_pct > 0 then p_until end
   where id = any(coalesce(p_items, '{}'));
  get diagnostics n = row_count;
  return n;
end $$;

revoke all on function public._sale_on(public.items) from public, anon, authenticated;
revoke all on function public._price(public.items) from public, anon, authenticated;
revoke all on function public.admin_items_discount(text, text[], integer, timestamptz) from public, anon, authenticated;
grant execute on function public.admin_items_discount(text, text[], integer, timestamptz) to anon, authenticated;
