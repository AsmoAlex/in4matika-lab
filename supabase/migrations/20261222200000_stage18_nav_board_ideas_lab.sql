-- ============================================================
-- in4 lab · Етап 18: спільна шапка сайту, Байтси в рейтингу,
-- пропозиції учнів (до 3 на день, з фото), хто дивився які товари,
-- динаміка по днях, сирі дані для експорту, тип уроку «Лабораторія».
-- ============================================================

-- ---------- уроки: новий тип «lab» + повний перелік для меню ----------
alter table public.lessons drop constraint if exists lessons_kind_check;
alter table public.lessons add constraint lessons_kind_check check (kind in ('lesson', 'practice', 'lab'));
insert into public.lessons (id, title, kind, url, open, sort) values
  ('lab1', 'Лабораторія №1', 'lab', 'laboratoria-01.html', false, 6)
on conflict (id) do nothing;

create or replace function public.lessons_state() returns jsonb
language sql stable security definer set search_path = public, extensions
as $$ select coalesce(jsonb_agg(jsonb_build_object('id', id, 'open', open, 'title', title, 'kind', kind, 'url', url) order by sort), '[]'::jsonb) from public.lessons $$;

-- ---------- коротка картка для шапки ----------
create or replace function public.student_brief(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students; l integer;
begin
  s := public._student_from(p_token); l := public.level_of(s.xp);
  return jsonb_build_object('id', s.id, 'nickname', s.nickname, 'xp', s.xp, 'coins', s.coins, 'level', l,
    'level_from', public.level_floor(l), 'level_to', public.level_floor(l + 1), 'avatar', s.avatar);
end $$;

-- ---------- рейтинг: + Байтси ----------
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
    select jsonb_agg(public._student_card(s.id, false) || jsonb_build_object('me', s.id = me, 'coins', s.coins)
                     order by s.xp desc, s.nickname)
      from public.students s
     where not s.blocked and not s.hidden and s.nickname is not null), '[]'::jsonb);
end $$;

-- ---------- пропозиції учнів ----------
create table public.suggestions (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students on delete cascade,
  topic text not null default 'other' check (topic in ('costume', 'badge', 'bg', 'lesson', 'bug', 'other')),
  body text not null check (length(body) between 5 and 1000),
  status text not null default 'new' check (status in ('new', 'read', 'plan', 'done')),
  created_at timestamptz not null default now()
);
create table public.suggestion_images (
  id bigserial primary key,
  suggestion_id uuid not null references public.suggestions on delete cascade,
  data text not null
);
create index suggestions_student_idx on public.suggestions (student_id, created_at desc);
create index suggestion_images_idx on public.suggestion_images (suggestion_id);
alter table public.suggestions enable row level security;
alter table public.suggestion_images enable row level security;

create or replace function public._ideas_today(p_student uuid) returns integer
language sql stable security definer set search_path = public, extensions
as $$ select count(*)::integer from public.suggestions where student_id = p_student
        and (created_at at time zone 'Europe/Kyiv')::date = (now() at time zone 'Europe/Kyiv')::date $$;

create or replace function public._idea_paid(p_student uuid) returns boolean
language sql stable security definer set search_path = public, extensions
as $$ select exists (select 1 from public.ledger where student_id = p_student and source = 'idea') $$;

create or replace function public.student_ideas(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students;
begin
  s := public._student_from(p_token);
  return jsonb_build_object('left', greatest(0, 3 - public._ideas_today(s.id)), 'reward', not public._idea_paid(s.id),
    'list', coalesce((select jsonb_agg(x order by x.created_at desc) from (
       select g.id, g.topic, g.body, g.status, g.created_at,
              (select count(*) from public.suggestion_images i where i.suggestion_id = g.id) as images
         from public.suggestions g where g.student_id = s.id order by g.created_at desc limit 20) x), '[]'::jsonb));
end $$;

create or replace function public.student_idea_send(p_token text, p_topic text, p_body text, p_images jsonb default '[]'::jsonb) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students; gid uuid; b text := btrim(coalesce(p_body, '')); im text; pay boolean; imgs jsonb := coalesce(p_images, '[]'::jsonb); lvl0 integer;
begin
  s := public._student_from(p_token);
  perform 1 from public.students where id = s.id for update;   -- дві вкладки не обійдуть ліміт і нагороду
  if length(b) < 5 then raise exception 'Напиши хоча б кілька слів 🙂' using errcode = 'P0001', hint = 'body'; end if;
  if length(b) > 1000 then raise exception 'Задовго: до 1000 символів.' using errcode = 'P0001', hint = 'body'; end if;
  if public._ideas_today(s.id) >= 3 then
    raise exception 'Сьогодні ти вже надіслав 3 пропозиції. Повертайся завтра!' using errcode = 'P0001', hint = 'limit';
  end if;
  if jsonb_typeof(imgs) <> 'array' or jsonb_array_length(imgs) > 3 then
    raise exception 'Можна прикріпити до 3 фото.' using errcode = 'P0001', hint = 'images';
  end if;
  if jsonb_array_length(imgs) > 0 and pg_total_relation_size('public.suggestion_images') > 150 * 1024 * 1024 then
    raise exception 'Сховище для фото заповнене. Надішли пропозицію без фото.' using errcode = 'P0001', hint = 'images';
  end if;
  insert into public.suggestions (student_id, topic, body)
  values (s.id, case when p_topic in ('costume', 'badge', 'bg', 'lesson', 'bug') then p_topic else 'other' end, b) returning id into gid;
  for im in select jsonb_array_elements_text(imgs) loop
    if length(im) > 500000 or im !~ '^data:image/(jpeg|png|webp);base64,[A-Za-z0-9+/]+=*$' then
      raise exception 'Це фото не підходить. Спробуй інше.' using errcode = 'P0001', hint = 'images';
    end if;
    insert into public.suggestion_images (suggestion_id, data) values (gid, im);
  end loop;
  pay := not public._idea_paid(s.id); lvl0 := public.level_of(s.xp);
  if pay then perform public._award(s.id, 10, 5, 'Перша пропозиція для in4 💡', 'idea'); end if;
  select * into s from public.students where id = s.id;
  return jsonb_build_object('id', gid, 'rewarded', pay, 'xp', case when pay then 10 else 0 end, 'coins', case when pay then 5 else 0 end,
    'left', greatest(0, 3 - public._ideas_today(s.id)), 'level_before', lvl0, 'level_after', public.level_of(s.xp));
end $$;

create or replace function public.admin_ideas(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  return coalesce((select jsonb_agg(jsonb_build_object('id', g.id, 'student_id', s.id, 'student', s.real_name, 'nickname', s.nickname, 'class', s.class_label,
      'topic', g.topic, 'body', g.body, 'status', g.status, 'created_at', g.created_at,
      'images', (select count(*) from public.suggestion_images i where i.suggestion_id = g.id)) order by g.created_at desc)
    from public.suggestions g join public.students s on s.id = g.student_id), '[]'::jsonb);
end $$;

create or replace function public.admin_idea_images(p_token text, p_id uuid) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  return coalesce((select jsonb_agg(data order by id) from public.suggestion_images where suggestion_id = p_id), '[]'::jsonb);
end $$;

create or replace function public.admin_ideas_new(p_token text) returns integer
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  return (select count(*)::integer from public.suggestions where status = 'new');
end $$;

create or replace function public.admin_idea_set(p_token text, p_id uuid, p_status text) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  if p_status not in ('new', 'read', 'plan', 'done') then raise exception 'Невідомий статус.' using errcode = 'P0001'; end if;
  update public.suggestions set status = p_status where id = p_id;
  if not found then raise exception 'Пропозицію не знайдено.' using errcode = 'P0001'; end if;
end $$;

create or replace function public.admin_idea_delete(p_token text, p_id uuid) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  delete from public.suggestions where id = p_id;
end $$;

-- ---------- аналітика: по днях на учня + хто який товар дивився ----------
create or replace function public.admin_insights(p_token text, p_from date default null, p_to date default null) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare f timestamptz; t timestamptz;
begin
  perform public._admin_from(p_token);
  f := (coalesce(p_from, date '2026-12-15'))::timestamp at time zone 'Europe/Kyiv';
  t := (coalesce(p_to, (now() at time zone 'Europe/Kyiv')::date) + 1)::timestamp at time zone 'Europe/Kyiv';
  return (
  with st as (select * from public.students where not test_account),
  u as (
    select a.student_id sid, (a.at at time zone 'Europe/Kyiv')::date d, a.secs sec,
           case when public._in_lesson(st.class_label, a.at) then 0 else a.secs end outs,
           case when a.kind in ('lesson', 'practice', 'editor') and not public._in_lesson(st.class_label, a.at) then a.secs else 0 end study,
           0 tasks, 0 runs, 0::bigint ms, 0 len, 0 xp, 0 spent, 0 buys, 0 opens, 0 looks
      from public.activity a join st on st.id = a.student_id
    union all
    select d.student_id, (d.done_at at time zone 'Europe/Kyiv')::date, 0, 0, 0, 1, coalesce((d.stats->>'runs')::integer, 0),
           coalesce((d.stats->>'ms')::bigint, 0), coalesce((d.stats->>'len')::integer, 0), 0, 0, 0, 0, 0
      from public.task_done d join st on st.id = d.student_id
    union all
    select l.student_id, (l.created_at at time zone 'Europe/Kyiv')::date, 0, 0, 0, 0, 0, 0, 0, greatest(l.d_xp, 0),
           case when l.source = 'shop' then greatest(-l.d_coins, 0) else 0 end, case when l.source = 'shop' and l.d_coins < 0 then 1 else 0 end, 0, 0
      from public.ledger l join st on st.id = l.student_id
    union all
    select e.student_id, (e.at at time zone 'Europe/Kyiv')::date, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
           case when e.type = 'shop_open' then 1 else 0 end, case when e.type in ('item_tap', 'item_want', 'buy_open') then 1 else 0 end
      from public.events e join st on st.id = e.student_id)
  select jsonb_build_object(
    'today', (now() at time zone 'Europe/Kyiv')::date,
    'days', coalesce((select jsonb_agg(x) from (
        select sid, d, sum(sec) sec, sum(outs) outs, sum(study) study, sum(tasks) tasks, sum(runs) runs, sum(ms) ms, sum(len) len,
               sum(xp) xp, sum(spent) spent, sum(buys) buys, sum(opens) opens, sum(looks) looks
          from u group by sid, d order by d) x), '[]'::jsonb),
    'views', coalesce((select jsonb_agg(x) from (
        select e.student_id sid, e.ref item, count(*) filter (where e.type = 'item_seen') seen,
               count(*) filter (where e.type = 'item_tap') taps, count(*) filter (where e.type = 'item_want') wants,
               count(*) filter (where e.type = 'buy_open') buys, count(*) filter (where e.type = 'buy_cancel') cancels,
               min(e.at) first_at, max(e.at) last_at,
               exists (select 1 from public.student_items si where si.student_id = e.student_id and si.item_id = e.ref and si.source = 'shop') bought
          from public.events e join st on st.id = e.student_id join public.items i on i.id = e.ref
         where e.type in ('item_seen', 'item_tap', 'item_want', 'buy_open', 'buy_cancel') and e.at >= f and e.at < t
         group by e.student_id, e.ref) x), '[]'::jsonb)));
end $$;

-- сирі дані для файлу аналізу: без справжніх імен і без фото
create or replace function public.admin_export_raw(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  return (
  with st as (select * from public.students where not test_account)
  select jsonb_build_object(
    'lessons', (select coalesce(jsonb_agg(to_jsonb(l) order by l.sort), '[]'::jsonb) from public.lessons l),
    'games', (select coalesce(jsonb_agg(to_jsonb(g) order by g.lesson, g.sort), '[]'::jsonb) from public.games g),
    'game_results', (select coalesce(jsonb_agg(to_jsonb(r)), '[]'::jsonb) from public.game_results r join st on st.id = r.student_id),
    'ledger', (select coalesce(jsonb_agg(jsonb_build_object('student_id', l.student_id, 'at', l.created_at, 'xp', l.d_xp, 'coins', l.d_coins, 'reason', l.reason, 'source', l.source) order by l.id), '[]'::jsonb)
                 from public.ledger l join st on st.id = l.student_id),
    'pages', (select coalesce(jsonb_agg(x), '[]'::jsonb) from (
        select a.student_id, (a.at at time zone 'Europe/Kyiv')::date as day, a.kind, a.page, split_part(a.device, ':', 1) as device,
               public._in_lesson(st.class_label, a.at) as in_lesson, sum(a.secs) as secs
          from public.activity a join st on st.id = a.student_id group by 1, 2, 3, 4, 5, 6 order by 2) x),
    'events', (select coalesce(jsonb_agg(x), '[]'::jsonb) from (
        select e.student_id, (e.at at time zone 'Europe/Kyiv')::date as day, e.type, e.ref, count(*) as n
          from public.events e join st on st.id = e.student_id group by 1, 2, 3, 4 order by 2) x),
    'drafts_unfinished', (select coalesce(jsonb_agg(jsonb_build_object('student_id', d.student_id, 'task', d.task_id, 'started_at', d.started_at, 'updated_at', d.updated_at, 'stats', d.stats)), '[]'::jsonb)
        from public.task_drafts d join st on st.id = d.student_id
       where not exists (select 1 from public.task_done x where x.student_id = d.student_id and x.task_id = d.task_id)),
    'ideas', (select coalesce(jsonb_agg(jsonb_build_object('student_id', g.student_id, 'topic', g.topic, 'body', g.body, 'status', g.status, 'at', g.created_at) order by g.created_at), '[]'::jsonb)
        from public.suggestions g join st on st.id = g.student_id)));
end $$;

do $$
declare fn text;
begin
  foreach fn in array array['_ideas_today(uuid)', '_idea_paid(uuid)'] loop
    execute 'revoke all on function public.' || fn || ' from public, anon, authenticated';
  end loop;
  foreach fn in array array['student_brief(text)', 'student_ideas(text)', 'student_idea_send(text, text, text, jsonb)', 'admin_ideas(text)',
      'admin_idea_images(text, uuid)', 'admin_ideas_new(text)', 'admin_idea_set(text, uuid, text)', 'admin_idea_delete(text, uuid)',
      'admin_insights(text, date, date)', 'admin_export_raw(text)'] loop
    execute 'revoke all on function public.' || fn || ' from public, anon, authenticated';
    execute 'grant execute on function public.' || fn || ' to anon, authenticated';
  end loop;
end $$;
