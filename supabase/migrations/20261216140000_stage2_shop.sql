-- ============================================================
-- in4 lab · Магазин і робот: товари (костюми), покупки за Байтси,
-- збереження вигляду робота з перевіркою рівня на сервері.
-- ============================================================
create table public.items (
  id text primary key,
  kind text not null default 'costume',
  name text not null,
  description text not null default '',
  price integer not null check (price >= 0),
  min_level integer not null default 1 check (min_level >= 1),
  rarity text not null default 'common',
  active boolean not null default true,
  sort integer not null default 100,
  created_at timestamptz not null default now()
);
create table public.student_items (
  student_id uuid not null references public.students on delete cascade,
  item_id text not null references public.items on delete cascade,
  source text not null default 'shop',
  acquired_at timestamptz not null default now(),
  primary key (student_id, item_id)
);
alter table public.items enable row level security;
alter table public.student_items enable row level security;

insert into public.items (id, name, description, price, min_level, rarity, sort) values
  ('costume-frog',    'Жабеня',            'Зелене худі з великими очима на маківці',        120, 1, 'common', 10),
  ('costume-ninja',   'Ніндзя',            'Чорний костюм і червона пов''язка з хвостиками', 180, 2, 'common', 20),
  ('costume-pumpkin', 'Гарбуз',            'Голова-гарбуз із хвостиком і теплим сяйвом',     200, 2, 'rare',   30),
  ('costume-mummy',   'Мумія',             'Бинти з голови до п''ят',                          220, 3, 'rare',   40),
  ('costume-astro',   'Астронавт',         'Скафандр, антена і ранець з киснем',              250, 3, 'rare',   50),
  ('costume-angler',  'Глибоководна риба', 'Рожева риба з ліхтариком на вудці',               300, 4, 'epic',   60),
  ('costume-king',    'Король класу',      'Золота корона й королівська мантія',               500, 5, 'legend', 70)
on conflict (id) do nothing;

-- рівні відкриття кольорів і емоцій (дзеркало assets/robot.js)
create or replace function public._color_level(c text) returns integer
language sql immutable as $$
  select case c
    when 'blue' then 1 when 'orange' then 1 when 'lime' then 1 when 'white' then 1 when 'black' then 1
    when 'red' then 2 when 'pink' then 3 when 'teal' then 4 when 'yellow' then 5
    when 'sky' then 6 when 'violet' then 7 when 'mint' then 8 else null end
$$;
create or replace function public._emotion_level(e text) returns integer
language sql immutable as $$
  select case e
    when 'normal' then 1 when 'happy' then 1 when 'love' then 1 when 'wow' then 1 when 'sleepy' then 1
    when 'angry' then 3 when 'dizzy' then 4 when 'rich' then 5 when 'confused' then 6
    when 'wink' then 7 when 'cry' then 8 when 'cool' then 10 else null end
$$;

-- картка учня тепер містить його речі
create or replace function public._student_items(p_id uuid) returns jsonb
language sql stable security definer set search_path = public
as $$ select coalesce(jsonb_agg(si.item_id order by si.acquired_at), '[]'::jsonb) from public.student_items si where si.student_id = p_id $$;

create or replace function public.student_me(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students;
begin
  s := public._student_from(p_token);
  return public._student_card(s.id, true) || jsonb_build_object('items', public._student_items(s.id));
end $$;

create or replace function public.student_set_avatar(p_token text, p_hoodie text, p_accent text,
  p_shoes text, p_emotion text, p_costume text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students; lv integer; c text;
begin
  s := public._student_from(p_token);
  lv := public.level_of(s.xp);
  foreach c in array array[p_hoodie, p_accent, p_shoes] loop
    if public._color_level(c) is null then
      raise exception 'Невідомий колір.' using errcode = 'P0001';
    end if;
    if public._color_level(c) > lv then
      raise exception 'Цей колір відкриється на % рівні.', public._color_level(c) using errcode = 'P0001';
    end if;
  end loop;
  if public._emotion_level(p_emotion) is null then
    raise exception 'Невідома емоція.' using errcode = 'P0001';
  end if;
  if public._emotion_level(p_emotion) > lv then
    raise exception 'Ця емоція відкриється на % рівні.', public._emotion_level(p_emotion) using errcode = 'P0001';
  end if;
  if nullif(p_costume, '') is not null and not exists (
       select 1 from public.student_items where student_id = s.id and item_id = p_costume) then
    raise exception 'Спершу купи цей костюм у магазині.' using errcode = 'P0001';
  end if;
  update public.students set avatar = jsonb_build_object(
    'hoodie', p_hoodie, 'accent', p_accent, 'shoes', p_shoes, 'emotion', p_emotion,
    'costume', nullif(p_costume, '')) where id = s.id;
  return public.student_me(p_token);
end $$;

create or replace function public.shop_list(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students;
begin
  s := public._student_from(p_token);
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', i.id, 'kind', i.kind, 'name', i.name, 'description', i.description, 'price', i.price,
      'min_level', i.min_level, 'rarity', i.rarity,
      'owned', exists (select 1 from public.student_items si where si.student_id = s.id and si.item_id = i.id)
    ) order by i.sort, i.price)
    from public.items i where i.active), '[]'::jsonb);
end $$;

create or replace function public.shop_buy(p_token text, p_item text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students; it public.items;
begin
  s := public._student_from(p_token);
  select * into it from public.items where id = p_item and active;
  if not found then raise exception 'Цього товару вже немає в магазині.' using errcode = 'P0001'; end if;
  if exists (select 1 from public.student_items where student_id = s.id and item_id = it.id) then
    raise exception 'У тебе вже є «%».', it.name using errcode = 'P0001';
  end if;
  if public.level_of(s.xp) < it.min_level then
    raise exception '«%» відкривається з % рівня.', it.name, it.min_level using errcode = 'P0001';
  end if;
  select * into s from public.students where id = s.id for update;
  if s.coins < it.price then
    raise exception 'Не вистачає Байтсів: потрібно %, у тебе %.', it.price, s.coins using errcode = 'P0001';
  end if;
  perform public._award(s.id, 0, -it.price, 'Покупка «' || it.name || '»', 'shop');
  insert into public.student_items (student_id, item_id, source) values (s.id, it.id, 'shop');
  return public.student_me(p_token);
end $$;

-- ---------- адмінка ----------
create or replace function public.admin_overview(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  return jsonb_build_object(
    'students', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', s.id, 'real_name', s.real_name, 'class_label', s.class_label, 'nickname', s.nickname,
        'code_tail', s.code_tail, 'xp', s.xp, 'coins', s.coins, 'level', public.level_of(s.xp),
        'blocked', s.blocked, 'last_seen', s.last_seen, 'created_at', s.created_at, 'avatar', s.avatar,
        'badges', (select coalesce(jsonb_agg(sb.badge_id), '[]'::jsonb) from public.student_badges sb where sb.student_id = s.id),
        'items', public._student_items(s.id)
      ) order by s.class_label, s.real_name) from public.students s), '[]'::jsonb),
    'badges', coalesce((select jsonb_agg(to_jsonb(b) order by b.created_at) from public.badges b), '[]'::jsonb),
    'items', coalesce((select jsonb_agg(to_jsonb(i) order by i.sort, i.price) from public.items i), '[]'::jsonb)
  );
end $$;

create or replace function public.admin_save_item(p_token text, p_id text, p_name text, p_description text,
  p_price integer, p_min_level integer, p_active boolean) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  update public.items set
    name = coalesce(nullif(btrim(p_name), ''), name),
    description = coalesce(p_description, description),
    price = greatest(0, coalesce(p_price, price)),
    min_level = greatest(1, coalesce(p_min_level, min_level)),
    active = coalesce(p_active, active)
  where id = p_id;
  if not found then raise exception 'Товар не знайдено.' using errcode = 'P0001'; end if;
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
    insert into public.student_items (student_id, item_id, source) values (sid, it.id, 'gift') on conflict do nothing;
    if found then
      insert into public.ledger (student_id, reason, source) values (sid, 'Подарунок від вчителя: «' || it.name || '»', 'gift');
      n := n + 1;
    end if;
  end loop;
  return n;
end $$;

create or replace function public.admin_take_item(p_token text, p_student uuid, p_item text) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  delete from public.student_items where student_id = p_student and item_id = p_item;
  update public.students set avatar = avatar - 'costume'
   where id = p_student and avatar->>'costume' = p_item;
end $$;

revoke all on all functions in schema public from public, anon, authenticated;
grant execute on function
  public.ping(), public.level_of(integer), public.level_floor(integer),
  public.student_login(text), public.student_me(text), public.student_set_nickname(text, text),
  public.student_logout(text), public.leaderboard(text),
  public.student_set_avatar(text, text, text, text, text, text), public.shop_list(text), public.shop_buy(text, text),
  public.admin_exists(), public.admin_setup(text, text), public.admin_login(text, text),
  public.admin_overview(text), public.admin_create_student(text, text, text),
  public.admin_reset_code(text, uuid), public.admin_update_student(text, uuid, text, text, text, boolean),
  public.admin_delete_student(text, uuid), public.admin_award(text, uuid[], integer, integer, text),
  public.admin_give_badge(text, uuid[], text, text), public.admin_take_badge(text, uuid, text),
  public.admin_save_badge(text, text, text, text, text, text), public.admin_delete_badge(text, text),
  public.admin_ledger(text, uuid), public.admin_logout(text),
  public.admin_save_item(text, text, text, text, integer, integer, boolean),
  public.admin_give_item(text, uuid[], text), public.admin_take_item(text, uuid, text)
to anon, authenticated;

update public.app_meta set value = 'v2-shop', updated_at = now() where key = 'schema';
