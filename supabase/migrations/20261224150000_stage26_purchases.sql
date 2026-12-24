-- Етап 26: усі покупки в аналітиці магазину. Раніше «Купили» рахувалося лише за student_items,
-- тож бейджі (лежать у student_badges), забрані й зняті з продажу речі випадали. Джерело правди — журнал списань.
-- Покупка й видача речі йдуть в одній транзакції, тому їхній час збігається; якщо речі вже немає — шукаємо за назвою.
create or replace function public.admin_purchases(p_token text, p_from date default null, p_to date default null) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare f timestamptz; t timestamptz;
begin
  perform public._admin_from(p_token);
  f := (coalesce(p_from, date '2026-12-15'))::timestamp at time zone 'Europe/Kyiv';
  t := (coalesce(p_to, (now() at time zone 'Europe/Kyiv')::date) + 1)::timestamp at time zone 'Europe/Kyiv';
  return coalesce((select jsonb_agg(jsonb_build_object('sid', l.student_id, 'at', l.created_at, 'price', -l.d_coins, 'item', i.id, 'kind', i.kind, 'active', coalesce(i.active, false),
      'name', coalesce(i.name, l.nm, l.reason)) order by l.created_at desc)
    from (select x.*, substring(x.reason from '^Покупка «(.*)»( \(знижка \d+%\))?$') nm from public.ledger x
           where x.source = 'shop' and x.d_coins < 0 and x.created_at >= f and x.created_at < t) l
    join public.students st on st.id = l.student_id and not st.test_account
    left join lateral (
      select it.* from public.items it
       where exists (select 1 from public.student_items si where si.student_id = l.student_id and si.item_id = it.id and si.source = 'shop' and si.acquired_at = l.created_at)
          or exists (select 1 from public.student_badges sb where sb.student_id = l.student_id and it.kind = 'badge' and sb.badge_id = it.badge_id and sb.awarded_at = l.created_at)
          or it.name = l.nm
       order by (it.name = l.nm) desc, it.active desc limit 1) i on true), '[]'::jsonb);
end $$;
revoke all on function public.admin_purchases(text, date, date) from public, anon, authenticated;
grant execute on function public.admin_purchases(text, date, date) to anon, authenticated;
