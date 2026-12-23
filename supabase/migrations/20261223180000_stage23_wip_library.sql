-- ============================================================
-- in4 · Етап 23: бібліотека «В розробці».
-- Нові костюми й емоції живуть у assets/robot-new.js; учні бачать їх лише після запуску з адмінки:
-- костюм → рядок у items, емоція → рядок у emotion_drops.
-- ============================================================
create table public.emotion_drops (
  id text primary key check (id ~ '^[a-z0-9-]{2,30}$'),
  name text not null,
  min_level integer not null default 1 check (min_level between 1 and 50),
  active boolean not null default true,
  created_at timestamptz not null default now()
);
alter table public.emotion_drops enable row level security;
revoke all on public.emotion_drops from anon, authenticated;

-- базові емоції — як були; запущені — з таблиці
create or replace function public._emotion_level(e text) returns integer
language sql stable security definer set search_path = public as $$
  select coalesce(case e
    when 'normal' then 1 when 'happy' then 1 when 'love' then 1 when 'wow' then 1 when 'sleepy' then 1
    when 'angry' then 3 when 'dizzy' then 4 when 'rich' then 5 when 'confused' then 6
    when 'wink' then 7 when 'cry' then 8 when 'cool' then 10 else null end,
    (select d.min_level from public.emotion_drops d where d.id = e and d.active))
$$;

-- відкритий список запущених емоцій (секретів немає: лише назва й рівень)
create or replace function public.emotions_live() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', name, 'level', min_level) order by min_level, created_at), '[]'::jsonb)
    from public.emotion_drops where active
$$;

create or replace function public.admin_launch_emotion(p_token text, p_id text, p_name text, p_level integer, p_active boolean) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  if coalesce(p_id, '') !~ '^[a-z0-9-]{2,30}$' or nullif(btrim(p_name), '') is null then raise exception 'Перевірте назву емоції.' using errcode = 'P0001'; end if;
  if p_id in ('normal','happy','love','wow','sleepy','angry','dizzy','rich','confused','wink','cry','cool') then raise exception 'Це базова емоція, вона вже доступна.' using errcode = 'P0001'; end if;
  insert into public.emotion_drops (id, name, min_level, active)
    values (p_id, left(btrim(p_name), 40), least(50, greatest(1, coalesce(p_level, 1))), coalesce(p_active, true))
    on conflict (id) do update set name = excluded.name, min_level = excluded.min_level, active = excluded.active;
  -- сховали емоцію — у кого вона стояла, повертаємо «Радість», щоб робот зберігався без помилок
  if not coalesce(p_active, true) then
    update public.students set avatar = jsonb_set(avatar, '{emotion}', '"happy"') where avatar->>'emotion' = p_id;
  end if;
end $$;

create or replace function public.admin_launch_costume(p_token text, p_id text, p_name text, p_description text,
  p_price integer, p_min_level integer, p_rarity text, p_active boolean) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  if coalesce(p_id, '') !~ '^costume-[a-z0-9-]{2,30}$' or nullif(btrim(p_name), '') is null then raise exception 'Перевірте назву костюма.' using errcode = 'P0001'; end if;
  if p_price is null or p_price < 0 then raise exception 'Вкажіть ціну.' using errcode = 'P0001'; end if;
  if coalesce(p_rarity, '') not in ('common', 'rare', 'epic', 'legend') then raise exception 'Невідома рідкісність.' using errcode = 'P0001'; end if;
  if exists (select 1 from public.items where id = p_id) then raise exception 'Цей костюм уже запущено: змінюйте його у вкладці «Магазин».' using errcode = 'P0001'; end if;
  insert into public.items (id, kind, name, description, price, min_level, rarity, active, sort)
    values (p_id, 'costume', left(btrim(p_name), 40), left(coalesce(p_description, ''), 120), p_price, greatest(1, coalesce(p_min_level, 1)), p_rarity, coalesce(p_active, true),
      coalesce((select max(sort) + 1 from public.items where kind = 'costume'), 100));
end $$;

do $$
declare fn text;
begin
  foreach fn in array array['emotions_live()', 'admin_launch_emotion(text, text, text, integer, boolean)',
      'admin_launch_costume(text, text, text, text, integer, integer, text, boolean)'] loop
    execute 'revoke all on function public.' || fn || ' from public, anon, authenticated';
    execute 'grant execute on function public.' || fn || ' to anon, authenticated';
  end loop;
end $$;
