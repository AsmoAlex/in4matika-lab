-- Етап 29: особисте вручення бейджа — учень бачить скриню з бейджем і словами вчителя при вході в кабінет.
-- gift = true лише для вручених учителем (бейджі за завдання, ігри й покупки мають власні вікна).
alter table public.student_badges add column if not exists gift boolean not null default false;
alter table public.student_badges add column if not exists gift_seen_at timestamptz;

create or replace function public.admin_give_badge(p_token text, p_students uuid[], p_badge text, p_reason text)
returns integer
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare sid uuid; n integer := 0; b public.badges;
begin
  perform public._admin_from(p_token);
  select * into b from public.badges where id = p_badge;
  if not found then raise exception 'Бейдж не знайдено.' using errcode = 'P0001'; end if;
  foreach sid in array coalesce(p_students, '{}') loop
    insert into public.student_badges (student_id, badge_id, reason, gift)
    values (sid, p_badge, nullif(btrim(p_reason), ''), true) on conflict do nothing;
    if found then
      insert into public.ledger (student_id, reason, source)
      values (sid, 'Бейдж «' || b.name || '»' || coalesce(': ' || nullif(btrim(p_reason), ''), ''), 'badge');
      n := n + 1;
    end if;
  end loop;
  return n;
end $$;

create or replace function public.admin_give_item(p_token text, p_students uuid[], p_item text) returns integer
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare sid uuid; n integer := 0; it public.items;
begin
  perform public._admin_from(p_token);
  select * into it from public.items where id = p_item;
  if not found then raise exception 'Товар не знайдено.' using errcode = 'P0001'; end if;
  foreach sid in array coalesce(p_students, '{}') loop
    if it.kind = 'badge' then
      insert into public.student_badges (student_id, badge_id, reason, gift) values (sid, it.badge_id, 'Подарунок від вчителя', true) on conflict do nothing;
    else
      insert into public.student_items (student_id, item_id, source) values (sid, it.id, 'gift') on conflict do nothing;
    end if;
    if found then
      insert into public.ledger (student_id, reason, source) values (sid, 'Подарунок від вчителя: «' || it.name || '»', 'gift');
      n := n + 1;
    end if;
  end loop;
  return n;
end $$;

-- ще не відкриті вручення, від найдавнішого
create or replace function public.student_gifts(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students;
begin
  s := public._student_from(p_token);
  return coalesce((
    select jsonb_agg(jsonb_build_object('badge_id', b.id, 'name', b.name, 'emoji', b.emoji, 'art', b.art, 'design', b.design,
             'reason', nullif(sb.reason, 'Подарунок від вчителя'),
             'rarity', coalesce((select i.rarity from public.items i where i.badge_id = b.id limit 1), 'epic')) order by sb.awarded_at, b.id)
      from public.student_badges sb join public.badges b on b.id = sb.badge_id
     where sb.student_id = s.id and sb.gift and sb.gift_seen_at is null), '[]'::jsonb);
end $$;

create or replace function public.student_gift_seen(p_token text, p_badge text) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students;
begin
  s := public._student_from(p_token);
  update public.student_badges set gift_seen_at = now()
   where student_id = s.id and badge_id = p_badge and gift and gift_seen_at is null;
end $$;

-- шапка сайту: скільки вручень чекає
create or replace function public.student_brief(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students; l integer;
begin
  s := public._student_from(p_token); l := public.level_of(s.xp);
  return jsonb_build_object('id', s.id, 'nickname', s.nickname, 'xp', s.xp, 'coins', s.coins, 'level', l,
    'level_from', public.level_floor(l), 'level_to', public.level_floor(l + 1), 'avatar', s.avatar,
    'gifts', (select count(*) from public.student_badges sb where sb.student_id = s.id and sb.gift and sb.gift_seen_at is null));
end $$;

-- бейджі, які вчитель уже вручив 25.12.2026: теж мають прийти скринею
do $$
declare n integer; k integer;
begin
  update public.student_badges sb set gift = true
   where sb.awarded_at >= '2026-12-25 00:00+02'
     and sb.reason is distinct from 'Куплено в магазині' and coalesce(sb.reason, '') not like 'Усі призи гри «%'
     and exists (select 1 from public.ledger l where l.student_id = sb.student_id and l.created_at = sb.awarded_at
                  and (l.source = 'badge' or l.source = 'gift' and l.reason like 'Подарунок від вчителя:%'));
  get diagnostics n = row_count;
  select count(distinct student_id) into k from public.student_badges where gift;
  raise notice 'stage29: вручень %, учнів %', n, k;
end $$;

do $$
declare fn text;
begin
  foreach fn in array array['student_gifts(text)', 'student_gift_seen(text, text)'] loop
    execute 'revoke all on function public.' || fn || ' from public, anon, authenticated';
    execute 'grant execute on function public.' || fn || ' to anon, authenticated';
  end loop;
end $$;
