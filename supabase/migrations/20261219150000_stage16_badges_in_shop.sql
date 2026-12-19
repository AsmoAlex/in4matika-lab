-- ============================================================
-- in4 lab · Етап 16: будь-який бейдж (зокрема з конструктора)
-- можна виставити в магазин — по одному або кілька одразу.
-- Товар бейджа: items.kind = 'badge', items.badge_id → badges.
-- Зняття з продажу лише вимикає товар: у тих, хто купив, бейдж лишається.
-- ============================================================
create or replace function public.admin_badges_to_shop(p_token text, p_badges text[], p_active boolean,
  p_price integer default null, p_min_level integer default null, p_rarity text default null) returns integer
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare bid text; b public.badges; it public.items; n integer := 0;
begin
  perform public._admin_from(p_token);
  if p_rarity is not null and p_rarity not in ('common', 'rare', 'epic', 'legend') then
    raise exception 'Невідома рідкість.' using errcode = 'P0001';
  end if;
  foreach bid in array coalesce(p_badges, '{}') loop
    select * into b from public.badges where id = bid;
    if not found then continue; end if;
    select * into it from public.items where badge_id = bid order by active desc, id limit 1;
    if found then
      update public.items set active = coalesce(p_active, active),
        price = greatest(0, coalesce(p_price, price)),
        min_level = greatest(1, coalesce(p_min_level, min_level)),
        rarity = coalesce(p_rarity, rarity),
        name = 'Бейдж «' || b.name || '»',
        description = coalesce(nullif(b.description, ''), 'Колекційний бейдж для вітрини')
      where id = it.id;
      n := n + 1;
    elsif p_active then
      insert into public.items (id, kind, name, description, price, min_level, rarity, sort, badge_id, active)
      values ('badge-' || bid, 'badge', 'Бейдж «' || b.name || '»',
              coalesce(nullif(b.description, ''), 'Колекційний бейдж для вітрини'),
              greatest(0, coalesce(p_price, 100)), greatest(1, coalesce(p_min_level, 1)), coalesce(p_rarity, 'common'),
              300 + (select count(*) from public.items where kind = 'badge'), bid, true)
      on conflict (id) do update set active = true, badge_id = excluded.badge_id, price = excluded.price,
        min_level = excluded.min_level, rarity = excluded.rarity, name = excluded.name, description = excluded.description;
      n := n + 1;
    end if;
  end loop;
  return n;
end $$;

revoke all on function public.admin_badges_to_shop(text, text[], boolean, integer, integer, text) from public, anon, authenticated;
grant execute on function public.admin_badges_to_shop(text, text[], boolean, integer, integer, text) to anon, authenticated;

-- перейменували бейдж — оновлюється й назва товару в магазині
create or replace function public._badge_item_sync() returns trigger
language plpgsql security definer set search_path = public, extensions
as $$
begin
  if new.name is distinct from old.name or new.description is distinct from old.description then
    update public.items set name = 'Бейдж «' || new.name || '»',
      description = coalesce(nullif(new.description, ''), 'Колекційний бейдж для вітрини')
    where badge_id = new.id;
  end if;
  return new;
end $$;
drop trigger if exists badge_item_sync on public.badges;
create trigger badge_item_sync after update on public.badges for each row execute function public._badge_item_sync();
revoke all on function public._badge_item_sync() from public, anon, authenticated;
