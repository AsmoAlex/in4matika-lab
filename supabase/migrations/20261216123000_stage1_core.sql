-- ============================================================
-- in4 lab · Етап 1: учні, коди входу, сесії, вчитель (адмін),
-- журнал нагород (XP + Байтси), бейджі, рейтинг.
-- Усі таблиці закриті (RLS без політик); доступ лише через
-- функції нижче, які перевіряють токен сесії.
-- ============================================================
create extension if not exists pgcrypto with schema extensions;

create table public.admins (
  id uuid primary key default gen_random_uuid(),
  username text not null unique,
  pw_hash text not null,
  created_at timestamptz not null default now()
);

create table public.students (
  id uuid primary key default gen_random_uuid(),
  real_name text not null,
  class_label text not null default '7',
  nickname text,
  code_hash text not null unique,
  code_tail text not null,
  xp integer not null default 0 check (xp >= 0),
  coins integer not null default 0 check (coins >= 0),
  avatar jsonb not null default '{}'::jsonb,
  blocked boolean not null default false,
  created_at timestamptz not null default now(),
  last_seen timestamptz
);
create unique index students_nickname_uq on public.students (lower(nickname));

create table public.sessions (
  token_hash text primary key,
  student_id uuid references public.students on delete cascade,
  admin_id uuid references public.admins on delete cascade,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  check ((student_id is null) <> (admin_id is null))
);

create table public.badges (
  id text primary key,
  name text not null,
  emoji text not null default '🏅',
  description text not null default '',
  color text not null default 'lime',
  created_at timestamptz not null default now()
);

create table public.student_badges (
  student_id uuid not null references public.students on delete cascade,
  badge_id text not null references public.badges on delete cascade,
  reason text,
  awarded_at timestamptz not null default now(),
  primary key (student_id, badge_id)
);

create table public.ledger (
  id bigserial primary key,
  student_id uuid not null references public.students on delete cascade,
  d_xp integer not null default 0,
  d_coins integer not null default 0,
  reason text not null,
  source text not null default 'admin',
  created_at timestamptz not null default now()
);
create index ledger_student_idx on public.ledger (student_id, created_at desc);

alter table public.admins enable row level security;
alter table public.students enable row level security;
alter table public.sessions enable row level security;
alter table public.badges enable row level security;
alter table public.student_badges enable row level security;
alter table public.ledger enable row level security;

insert into public.badges (id, name, emoji, description, color) values
  ('first-login', 'Перший вхід', '🚀', 'Зайшов у in4 вперше', 'blue'),
  ('first-print', 'Перший print()', '🖨️', 'Написав і запустив першу програму', 'lime'),
  ('helper', 'Помічник', '🤝', 'Допоміг однокласнику', 'pink'),
  ('bug-hunter', 'Мисливець на баги', '🐞', 'Знайшов і виправив помилку', 'red')
on conflict (id) do nothing;

-- ---------- службові функції (недоступні ззовні) ----------
create or replace function public._hash(t text) returns text
language sql immutable set search_path = public, extensions
as $$ select encode(extensions.digest(t, 'sha256'), 'hex') $$;

create or replace function public._new_token() returns text
language sql volatile set search_path = public, extensions
as $$ select encode(extensions.gen_random_bytes(24), 'hex') $$;

create or replace function public._gen_code() returns text
language plpgsql volatile set search_path = public, extensions
as $$
declare
  alphabet constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  b bytea := extensions.gen_random_bytes(8);
  r text := '';
begin
  for i in 0..7 loop
    r := r || substr(alphabet, (get_byte(b, i) % length(alphabet)) + 1, 1);
  end loop;
  return r;
end $$;

create or replace function public._norm_code(c text) returns text
language sql immutable
as $$
  select case when length(x) = 11 and left(x, 3) = 'IN4' then substr(x, 4) else x end
  from (select upper(regexp_replace(coalesce(c, ''), '[^A-Za-z0-9]', '', 'g')) as x) s
$$;

create or replace function public.level_of(p_xp integer) returns integer
language sql immutable
as $$ select greatest(1, floor((1 + sqrt(1 + greatest(p_xp, 0) / 12.5)) / 2)::integer) $$;

create or replace function public.level_floor(p_level integer) returns integer
language sql immutable
as $$ select 50 * p_level * (p_level - 1) $$;

create or replace function public._student_from(p_token text) returns public.students
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students;
begin
  select st.* into s
    from public.sessions se join public.students st on st.id = se.student_id
   where se.token_hash = public._hash(p_token) and se.expires_at > now();
  if not found then
    raise exception 'Сесія завершилась. Увійди ще раз.' using errcode = 'P0001', hint = 'auth';
  end if;
  if s.blocked then
    raise exception 'Акаунт тимчасово заблоковано. Звернись до вчителя.' using errcode = 'P0001', hint = 'blocked';
  end if;
  update public.students set last_seen = now() where id = s.id;
  return s;
end $$;

create or replace function public._admin_from(p_token text) returns uuid
language plpgsql stable security definer set search_path = public, extensions
as $$
declare a uuid;
begin
  select se.admin_id into a from public.sessions se
   where se.token_hash = public._hash(p_token) and se.expires_at > now() and se.admin_id is not null;
  if a is null then
    raise exception 'Потрібен вхід адміністратора.' using errcode = 'P0001', hint = 'auth';
  end if;
  return a;
end $$;

create or replace function public._student_card(p_id uuid, p_private boolean) returns jsonb
language sql stable security definer set search_path = public, extensions
as $$
  select jsonb_build_object(
    'id', s.id,
    'nickname', s.nickname,
    'xp', s.xp,
    'level', public.level_of(s.xp),
    'level_from', public.level_floor(public.level_of(s.xp)),
    'level_to', public.level_floor(public.level_of(s.xp) + 1),
    'avatar', s.avatar,
    'badges', coalesce((
      select jsonb_agg(jsonb_build_object('id', b.id, 'name', b.name, 'emoji', b.emoji,
                       'description', b.description, 'color', b.color, 'awarded_at', sb.awarded_at)
                       order by sb.awarded_at)
        from public.student_badges sb join public.badges b on b.id = sb.badge_id
       where sb.student_id = s.id), '[]'::jsonb)
  ) || case when p_private then jsonb_build_object(
    'coins', s.coins,
    'real_name', s.real_name,
    'class_label', s.class_label,
    'history', coalesce((
      select jsonb_agg(h order by h.created_at desc) from (
        select l.d_xp, l.d_coins, l.reason, l.source, l.created_at
          from public.ledger l where l.student_id = s.id
         order by l.created_at desc limit 30) h), '[]'::jsonb)
  ) else '{}'::jsonb end
  from public.students s where s.id = p_id
$$;

create or replace function public._award(p_student uuid, p_xp integer, p_coins integer, p_reason text, p_source text)
returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare cur integer;
begin
  select coins into cur from public.students where id = p_student for update;
  if not found then return; end if;
  -- штраф не може зробити баланс від'ємним
  if p_coins < 0 and cur + p_coins < 0 then p_coins := -cur; end if;
  update public.students
     set xp = greatest(0, xp + p_xp), coins = coins + p_coins
   where id = p_student;
  insert into public.ledger (student_id, d_xp, d_coins, reason, source)
  values (p_student, p_xp, p_coins, p_reason, p_source);
end $$;

-- ---------- учень ----------
create or replace function public.student_login(p_code text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students; tok text; first boolean;
begin
  perform pg_sleep(0.4); -- гальмуємо перебір кодів
  select * into s from public.students where code_hash = public._hash(public._norm_code(p_code));
  if not found then
    raise exception 'Код не підходить. Перевір літери й цифри.' using errcode = 'P0001', hint = 'code';
  end if;
  if s.blocked then
    raise exception 'Акаунт тимчасово заблоковано. Звернись до вчителя.' using errcode = 'P0001', hint = 'blocked';
  end if;
  first := s.last_seen is null;
  tok := public._new_token();
  insert into public.sessions (token_hash, student_id, expires_at)
  values (public._hash(tok), s.id, now() + interval '180 days');
  update public.students set last_seen = now() where id = s.id;
  if first then
    insert into public.student_badges (student_id, badge_id, reason)
    values (s.id, 'first-login', 'Ласкаво просимо в in4!') on conflict do nothing;
    perform public._award(s.id, 10, 5, 'Перший вхід у in4', 'system');
  end if;
  return jsonb_build_object('token', tok, 'first', first);
end $$;

create or replace function public.student_me(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students;
begin
  s := public._student_from(p_token);
  return public._student_card(s.id, true);
end $$;

create or replace function public.student_set_nickname(p_token text, p_nickname text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students; n text := btrim(coalesce(p_nickname, ''));
begin
  s := public._student_from(p_token);
  if s.nickname is not null then
    raise exception 'Нікнейм уже обрано. Змінити його може вчитель.' using errcode = 'P0001';
  end if;
  if n !~ '^[A-Za-zА-ЯҐЄІЇа-яґєії0-9_ -]{3,16}$' then
    raise exception 'Нікнейм: 3–16 символів — літери, цифри, пробіл, _ або -.' using errcode = 'P0001';
  end if;
  begin
    update public.students set nickname = n where id = s.id;
  exception when unique_violation then
    raise exception 'Такий нікнейм уже зайнятий. Спробуй інший.' using errcode = 'P0001';
  end;
  return public._student_card(s.id, true);
end $$;

create or replace function public.student_logout(p_token text) returns void
language sql volatile security definer set search_path = public, extensions
as $$ delete from public.sessions where token_hash = public._hash(p_token) $$;

create or replace function public.leaderboard(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare me uuid; is_admin boolean := false;
begin
  begin
    me := (public._student_from(p_token)).id;
  exception when others then
    perform public._admin_from(p_token); is_admin := true;
  end;
  return coalesce((
    select jsonb_agg(public._student_card(s.id, false) || jsonb_build_object('me', s.id = me)
                     order by s.xp desc, s.nickname)
      from public.students s
     where not s.blocked and s.nickname is not null), '[]'::jsonb);
end $$;

-- ---------- вчитель (адмін) ----------
create or replace function public.admin_exists() returns boolean
language sql stable security definer set search_path = public
as $$ select exists (select 1 from public.admins) $$;

create or replace function public.admin_setup(p_username text, p_password text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare a uuid; tok text;
begin
  if exists (select 1 from public.admins) then
    raise exception 'Адміністратор уже створений.' using errcode = 'P0001';
  end if;
  if length(coalesce(p_password, '')) < 8 or length(btrim(coalesce(p_username, ''))) < 3 then
    raise exception 'Логін — від 3 символів, пароль — від 8.' using errcode = 'P0001';
  end if;
  insert into public.admins (username, pw_hash)
  values (lower(btrim(p_username)), extensions.crypt(p_password, extensions.gen_salt('bf', 10)))
  returning id into a;
  tok := public._new_token();
  insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(tok), a, now() + interval '14 days');
  return jsonb_build_object('token', tok);
end $$;

create or replace function public.admin_login(p_username text, p_password text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare a public.admins; tok text;
begin
  perform pg_sleep(0.5);
  select * into a from public.admins where username = lower(btrim(coalesce(p_username, '')));
  if not found or a.pw_hash <> extensions.crypt(coalesce(p_password, ''), a.pw_hash) then
    raise exception 'Невірний логін або пароль.' using errcode = 'P0001';
  end if;
  tok := public._new_token();
  insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(tok), a.id, now() + interval '14 days');
  delete from public.sessions where expires_at < now();
  return jsonb_build_object('token', tok);
end $$;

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
        'blocked', s.blocked, 'last_seen', s.last_seen, 'created_at', s.created_at,
        'badges', (select coalesce(jsonb_agg(sb.badge_id), '[]'::jsonb) from public.student_badges sb where sb.student_id = s.id)
      ) order by s.class_label, s.real_name) from public.students s), '[]'::jsonb),
    'badges', coalesce((select jsonb_agg(to_jsonb(b) order by b.created_at) from public.badges b), '[]'::jsonb)
  );
end $$;

create or replace function public.admin_create_student(p_token text, p_real_name text, p_class text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare c text; sid uuid;
begin
  perform public._admin_from(p_token);
  if length(btrim(coalesce(p_real_name, ''))) < 2 then
    raise exception 'Вкажіть ім''я учня.' using errcode = 'P0001';
  end if;
  loop
    c := public._gen_code();
    exit when not exists (select 1 from public.students where code_hash = public._hash(c));
  end loop;
  insert into public.students (real_name, class_label, code_hash, code_tail)
  values (btrim(p_real_name), coalesce(nullif(btrim(p_class), ''), '7'), public._hash(c), right(c, 4))
  returning id into sid;
  return jsonb_build_object('id', sid, 'code', 'IN4-' || left(c, 4) || '-' || right(c, 4));
end $$;

create or replace function public.admin_reset_code(p_token text, p_student uuid) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare c text;
begin
  perform public._admin_from(p_token);
  loop
    c := public._gen_code();
    exit when not exists (select 1 from public.students where code_hash = public._hash(c));
  end loop;
  update public.students set code_hash = public._hash(c), code_tail = right(c, 4) where id = p_student;
  delete from public.sessions where student_id = p_student; -- старі входи більше не діють
  return jsonb_build_object('code', 'IN4-' || left(c, 4) || '-' || right(c, 4));
end $$;

create or replace function public.admin_update_student(p_token text, p_student uuid, p_real_name text,
  p_class text, p_nickname text, p_blocked boolean) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  begin
    update public.students set
      real_name = coalesce(nullif(btrim(p_real_name), ''), real_name),
      class_label = coalesce(nullif(btrim(p_class), ''), class_label),
      nickname = nullif(btrim(p_nickname), ''),
      blocked = coalesce(p_blocked, blocked)
    where id = p_student;
  exception when unique_violation then
    raise exception 'Такий нікнейм уже зайнятий.' using errcode = 'P0001';
  end;
  if p_blocked then delete from public.sessions where student_id = p_student; end if;
end $$;

create or replace function public.admin_delete_student(p_token text, p_student uuid) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  delete from public.students where id = p_student;
end $$;

create or replace function public.admin_award(p_token text, p_students uuid[], p_xp integer,
  p_coins integer, p_reason text) returns integer
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare sid uuid; n integer := 0;
begin
  perform public._admin_from(p_token);
  if length(btrim(coalesce(p_reason, ''))) < 2 then
    raise exception 'Вкажіть причину — учень її побачить в історії.' using errcode = 'P0001';
  end if;
  if coalesce(p_xp, 0) = 0 and coalesce(p_coins, 0) = 0 then
    raise exception 'Вкажіть XP або Байтси.' using errcode = 'P0001';
  end if;
  foreach sid in array coalesce(p_students, '{}') loop
    perform public._award(sid, coalesce(p_xp, 0), coalesce(p_coins, 0), btrim(p_reason), 'admin');
    n := n + 1;
  end loop;
  return n;
end $$;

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
    insert into public.student_badges (student_id, badge_id, reason)
    values (sid, p_badge, nullif(btrim(p_reason), '')) on conflict do nothing;
    if found then
      insert into public.ledger (student_id, reason, source)
      values (sid, 'Бейдж «' || b.name || '»' || coalesce(': ' || nullif(btrim(p_reason), ''), ''), 'badge');
      n := n + 1;
    end if;
  end loop;
  return n;
end $$;

create or replace function public.admin_take_badge(p_token text, p_student uuid, p_badge text) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  delete from public.student_badges where student_id = p_student and badge_id = p_badge;
end $$;

create or replace function public.admin_save_badge(p_token text, p_id text, p_name text, p_emoji text,
  p_description text, p_color text) returns text
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare bid text := coalesce(nullif(btrim(p_id), ''), 'b-' || substr(md5(random()::text), 1, 8));
begin
  perform public._admin_from(p_token);
  if length(btrim(coalesce(p_name, ''))) < 2 then
    raise exception 'Вкажіть назву бейджа.' using errcode = 'P0001';
  end if;
  insert into public.badges (id, name, emoji, description, color)
  values (bid, btrim(p_name), coalesce(nullif(btrim(p_emoji), ''), '🏅'), coalesce(btrim(p_description), ''),
          coalesce(nullif(p_color, ''), 'lime'))
  on conflict (id) do update set name = excluded.name, emoji = excluded.emoji,
    description = excluded.description, color = excluded.color;
  return bid;
end $$;

create or replace function public.admin_delete_badge(p_token text, p_id text) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  delete from public.badges where id = p_id;
end $$;

create or replace function public.admin_ledger(p_token text, p_student uuid default null) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  return coalesce((
    select jsonb_agg(r order by r.created_at desc) from (
      select l.id, l.student_id, s.real_name, s.nickname, l.d_xp, l.d_coins, l.reason, l.source, l.created_at
        from public.ledger l join public.students s on s.id = l.student_id
       where p_student is null or l.student_id = p_student
       order by l.created_at desc limit 300) r), '[]'::jsonb);
end $$;

create or replace function public.admin_logout(p_token text) returns void
language sql volatile security definer set search_path = public, extensions
as $$ delete from public.sessions where token_hash = public._hash(p_token) $$;

-- ---------- права ----------
revoke all on all functions in schema public from public, anon, authenticated;
grant execute on function
  public.ping(), public.level_of(integer), public.level_floor(integer),
  public.student_login(text), public.student_me(text), public.student_set_nickname(text, text),
  public.student_logout(text), public.leaderboard(text),
  public.admin_exists(), public.admin_setup(text, text), public.admin_login(text, text),
  public.admin_overview(text), public.admin_create_student(text, text, text),
  public.admin_reset_code(text, uuid), public.admin_update_student(text, uuid, text, text, text, boolean),
  public.admin_delete_student(text, uuid), public.admin_award(text, uuid[], integer, integer, text),
  public.admin_give_badge(text, uuid[], text, text), public.admin_take_badge(text, uuid, text),
  public.admin_save_badge(text, text, text, text, text, text), public.admin_delete_badge(text, text),
  public.admin_ledger(text, uuid), public.admin_logout(text)
to anon, authenticated;

update public.app_meta set value = 'v1-stage1', updated_at = now() where key = 'schema';
