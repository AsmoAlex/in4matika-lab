-- ============================================================
-- in4 lab · Етап 3: вхід з телефона за QR, вітрина бейджів,
-- місце в рейтингу, бейджі-етапи та за оцінки, колекційні бейджі
-- в магазині, 5 нових костюмів.
-- ============================================================

-- ---------- бейджі ----------
alter table public.badges add column if not exists tier text not null default 'special';
alter table public.badges add column if not exists art text;

update public.badges set name = 'Початківець', description = 'Зайшов у in4 і розібрався, як працюють бейджі',
  tier = 'milestone', art = 'beginner' where id = 'first-login';
update public.badges set art = 'first-print' where id = 'first-print';
update public.badges set art = 'helper' where id = 'helper';
update public.badges set art = 'bug-hunter' where id = 'bug-hunter';

insert into public.badges (id, name, emoji, description, color, tier, art) values
  ('hacker',   'Хакер',        '💻', 'Склав серйозний тест',                     'blue', 'milestone', 'hacker'),
  ('survivor', 'Виживший',     '🛡️', 'Пройшов курс до кінця',                    'red',  'milestone', 'survivor'),
  ('grade-10', 'На впевнених', '😎', 'Отримав 10 балів',                         'lime', 'grade', 'grade-10'),
  ('grade-11', 'Сюдиии',       '🤩', 'Отримав 11 балів',                         'pink', 'grade', 'grade-11'),
  ('grade-12', 'Іхпторовлщь',  '🏆', 'Ми просто не знаємо, що сказати. Ти тупо легенда і чемпіон. Хай всі це знають', 'gold', 'grade', 'grade-12'),
  ('col-cat',    'Піксель-кіт',   '🐱', 'Колекційний бейдж з магазину', 'vio',  'collectible', 'col-cat'),
  ('col-ghost',  'Привид коду',   '👻', 'Колекційний бейдж з магазину', 'blue', 'collectible', 'col-ghost'),
  ('col-rocket', 'Ракета',        '🚀', 'Колекційний бейдж з магазину', 'red',  'collectible', 'col-rocket'),
  ('col-dragon', 'Кубо-дракон',   '🐲', 'Колекційний бейдж з магазину', 'lime', 'collectible', 'col-dragon')
on conflict (id) do update set name = excluded.name, description = excluded.description, tier = excluded.tier, art = excluded.art;

-- вітрина: до 3 бейджів, які учень показує в рейтингу
alter table public.students add column if not exists showcase text[] not null default '{}';

-- ---------- магазин: костюми + колекційні бейджі ----------
alter table public.items add column if not exists badge_id text references public.badges on delete cascade;

update public.items set rarity = 'rare' where id = 'costume-astro';
update public.items set rarity = 'epic' where id = 'costume-angler';
update public.items set rarity = 'legend' where id = 'costume-king';

insert into public.items (id, kind, name, description, price, min_level, rarity, sort, badge_id) values
  ('costume-elf',      'costume', 'Ельф',          'Зелений ковпак з дзвіночком і гострі вушка',          150, 1, 'common', 72, null),
  ('costume-nicholas', 'costume', 'Святий Миколай','Червоний кожушок з хутром, борода й шапка з помпоном', 260, 2, 'rare',   74, null),
  ('costume-67',       'costume', '67',            'Леопардове худі, великі «6» і «7» на голові та фірмовий рух руками', 320, 3, 'epic', 76, null),
  ('costume-icezombie','costume', 'Зимовий зомбі', 'Крижане тіло, бурульки й зомбі-хода',                 350, 4, 'epic',   78, null),
  ('costume-wizard',   'costume', 'Воїн-Маг',      'Старий чаклун: капелюх, мантія і посох із магічним сяйвом', 600, 6, 'legend', 80, null),
  ('badge-cat',    'badge', 'Бейдж «Піксель-кіт»', 'Колекційний бейдж для вітрини', 80,  1, 'common', 200, 'col-cat'),
  ('badge-ghost',  'badge', 'Бейдж «Привид коду»', 'Колекційний бейдж для вітрини', 100, 1, 'rare',   210, 'col-ghost'),
  ('badge-rocket', 'badge', 'Бейдж «Ракета»',      'Колекційний бейдж для вітрини', 120, 2, 'rare',   220, 'col-rocket'),
  ('badge-dragon', 'badge', 'Бейдж «Кубо-дракон»', 'Колекційний бейдж для вітрини', 200, 3, 'epic',   230, 'col-dragon')
on conflict (id) do nothing;

-- ---------- картка учня: бейджі з tier/art, вітрина ----------
create or replace function public._badges_of(p_id uuid) returns jsonb
language sql stable security definer set search_path = public
as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', b.id, 'name', b.name, 'emoji', b.emoji, 'description', b.description,
         'color', b.color, 'tier', b.tier, 'art', b.art, 'awarded_at', sb.awarded_at) order by sb.awarded_at), '[]'::jsonb)
    from public.student_badges sb join public.badges b on b.id = sb.badge_id where sb.student_id = p_id
$$;

create or replace function public._rank_of(p_id uuid) returns integer
language sql stable security definer set search_path = public
as $$
  select r from (
    select id, row_number() over (order by xp desc, nickname) as r
      from public.students where not blocked and nickname is not null) t where t.id = p_id
$$;

create or replace function public._student_card(p_id uuid, p_private boolean) returns jsonb
language sql stable security definer set search_path = public, extensions
as $$
  select jsonb_build_object(
    'id', s.id, 'nickname', s.nickname, 'xp', s.xp,
    'level', public.level_of(s.xp),
    'level_from', public.level_floor(public.level_of(s.xp)),
    'level_to', public.level_floor(public.level_of(s.xp) + 1),
    'avatar', s.avatar,
    'badges', public._badges_of(s.id),
    'showcase', to_jsonb(s.showcase)
  ) || case when p_private then jsonb_build_object(
    'coins', s.coins, 'real_name', s.real_name, 'class_label', s.class_label,
    'rank', public._rank_of(s.id),
    'history', coalesce((
      select jsonb_agg(h order by h.created_at desc) from (
        select l.d_xp, l.d_coins, l.reason, l.source, l.created_at
          from public.ledger l where l.student_id = s.id
         order by l.created_at desc limit 30) h), '[]'::jsonb)
  ) else '{}'::jsonb end
  from public.students s where s.id = p_id
$$;

create or replace function public.student_set_showcase(p_token text, p_badges text[]) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students; b text; clean text[] := '{}';
begin
  s := public._student_from(p_token);
  foreach b in array coalesce(p_badges, '{}') loop
    if not exists (select 1 from public.student_badges where student_id = s.id and badge_id = b) then
      raise exception 'Цього бейджа в тебе ще немає.' using errcode = 'P0001';
    end if;
    if not (b = any(clean)) then clean := clean || b; end if;
  end loop;
  if array_length(clean, 1) > 3 then
    raise exception 'На вітрину можна поставити до 3 бейджів.' using errcode = 'P0001';
  end if;
  update public.students set showcase = clean where id = s.id;
  return public.student_me(p_token);
end $$;

-- ---------- магазин з бейджами ----------
create or replace function public._owns(p_student uuid, it public.items) returns boolean
language sql stable security definer set search_path = public
as $$
  select case when it.kind = 'badge'
    then exists (select 1 from public.student_badges where student_id = p_student and badge_id = it.badge_id)
    else exists (select 1 from public.student_items where student_id = p_student and item_id = it.id) end
$$;

create or replace function public.shop_list(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students;
begin
  s := public._student_from(p_token);
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', i.id, 'kind', i.kind, 'name', i.name, 'description', i.description, 'price', i.price,
      'min_level', i.min_level, 'rarity', i.rarity, 'badge_id', i.badge_id,
      'art', (select b.art from public.badges b where b.id = i.badge_id),
      'owned', public._owns(s.id, i)
    ) order by i.kind desc, i.sort, i.price)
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
  if public._owns(s.id, it) then raise exception 'У тебе вже є «%».', it.name using errcode = 'P0001'; end if;
  if public.level_of(s.xp) < it.min_level then
    raise exception '«%» відкривається з % рівня.', it.name, it.min_level using errcode = 'P0001';
  end if;
  select * into s from public.students where id = s.id for update;
  if s.coins < it.price then
    raise exception 'Не вистачає Байтсів: потрібно %, у тебе %.', it.price, s.coins using errcode = 'P0001';
  end if;
  perform public._award(s.id, 0, -it.price, 'Покупка «' || it.name || '»', 'shop');
  if it.kind = 'badge' then
    insert into public.student_badges (student_id, badge_id, reason) values (s.id, it.badge_id, 'Куплено в магазині');
  else
    insert into public.student_items (student_id, item_id, source) values (s.id, it.id, 'shop');
  end if;
  return public.student_me(p_token);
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
      insert into public.student_badges (student_id, badge_id, reason) values (sid, it.badge_id, 'Подарунок від вчителя') on conflict do nothing;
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

-- рейтинг: вітрина, місце, речі
create or replace function public.leaderboard(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare me uuid;
begin
  begin
    me := (public._student_from(p_token)).id;
  exception when others then
    perform public._admin_from(p_token);
  end;
  return coalesce((
    select jsonb_agg(public._student_card(s.id, false) || jsonb_build_object('me', s.id = me)
                     order by s.xp desc, s.nickname)
      from public.students s
     where not s.blocked and s.nickname is not null), '[]'::jsonb);
end $$;

-- ---------- вхід з телефона за QR ----------
create table public.login_links (
  code_hash text primary key,
  student_id uuid not null references public.students on delete cascade,
  expires_at timestamptz not null,
  used boolean not null default false
);
alter table public.login_links enable row level security;

create or replace function public.student_qr_link(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students; c text := encode(extensions.gen_random_bytes(12), 'hex');
begin
  s := public._student_from(p_token);
  delete from public.login_links where student_id = s.id or expires_at < now();
  insert into public.login_links (code_hash, student_id, expires_at)
  values (public._hash(c), s.id, now() + interval '3 minutes');
  return jsonb_build_object('code', c, 'expires_in', 180);
end $$;

create or replace function public.student_login_link(p_code text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare l public.login_links; s public.students; tok text;
begin
  select * into l from public.login_links where code_hash = public._hash(coalesce(p_code, '')) for update;
  if not found or l.used or l.expires_at < now() then
    raise exception 'QR-код уже не дійсний. Згенеруй новий на комп''ютері.' using errcode = 'P0001', hint = 'code';
  end if;
  update public.login_links set used = true where code_hash = l.code_hash;
  select * into s from public.students where id = l.student_id;
  if s.blocked then raise exception 'Акаунт тимчасово заблоковано.' using errcode = 'P0001', hint = 'blocked'; end if;
  tok := public._new_token();
  insert into public.sessions (token_hash, student_id, expires_at) values (public._hash(tok), s.id, now() + interval '180 days');
  return jsonb_build_object('token', tok);
end $$;

revoke all on all functions in schema public from public, anon, authenticated;
grant execute on function
  public.ping(), public.level_of(integer), public.level_floor(integer),
  public.student_login(text), public.student_me(text), public.student_set_nickname(text, text),
  public.student_logout(text), public.leaderboard(text),
  public.student_set_avatar(text, text, text, text, text, text), public.shop_list(text), public.shop_buy(text, text),
  public.student_set_showcase(text, text[]), public.student_qr_link(text), public.student_login_link(text),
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

update public.app_meta set value = 'v3-badges-qr', updated_at = now() where key = 'schema';
