-- Етап 10: аналітика для експерименту — активний час на платформі, розклад уроків, тестові акаунти.

-- тестовий акаунт: не враховується в аналітиці (і в рейтингу)
alter table public.students add column test_account boolean not null default false;
update public.students set test_account = true, hidden = true where lower(nickname) = 'sensei';

-- активність: сторінка раз на ~30 с повідомляє, що учень активний
create table public.activity (
  id bigserial primary key,
  student_id uuid not null references public.students on delete cascade,
  at timestamptz not null default now(),
  kind text not null check (kind in ('home', 'cabinet', 'lesson', 'practice', 'editor', 'other')),
  page text not null default '',
  secs smallint not null check (secs between 1 and 60)
);
create index activity_student_idx on public.activity (student_id, at desc);
create index activity_at_idx on public.activity (at);
alter table public.activity enable row level security;

-- розклад уроків інформатики (щоб відділити час «на уроці» від «поза уроком»)
create table public.lesson_slots (
  id bigserial primary key,
  class_label text not null,
  dow smallint not null check (dow between 1 and 7),       -- 1 = понеділок
  t_start time not null,
  t_end time not null check (t_end > t_start)
);
alter table public.lesson_slots enable row level security;

create or replace function public.student_ping(p_token text, p_kind text, p_page text, p_secs integer) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare sid uuid; last timestamptz; n integer;
begin
  select s.student_id into sid from public.sessions s
   where s.token_hash = public._hash(coalesce(p_token, '')) and s.expires_at > now() and s.student_id is not null;
  if sid is null then return; end if;                           -- без входу — нічого не пишемо
  select max(a.at) into last from public.activity a where a.student_id = sid and a.at > now() - interval '2 minutes';
  -- кілька відкритих вкладок не множать час: не більше секунд, ніж минуло від попереднього сигналу
  n := least(greatest(coalesce(p_secs, 0), 0), 35);
  if last is not null then n := least(n, floor(extract(epoch from now() - last))::integer); end if;
  if n < 1 then return; end if;
  insert into public.activity (student_id, kind, page, secs)
  values (sid, case when p_kind in ('home', 'cabinet', 'lesson', 'practice', 'editor') then p_kind else 'other' end,
          left(coalesce(p_page, ''), 60), n);
  update public.students set last_seen = now() where id = sid;
end $$;

create or replace function public.admin_set_test(p_token text, p_student uuid, p_test boolean) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  update public.students set test_account = coalesce(p_test, false) where id = p_student;
  if not found then raise exception 'Учня не знайдено.' using errcode = 'P0001'; end if;
end $$;

create or replace function public.admin_save_slots(p_token text, p_slots jsonb) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  delete from public.lesson_slots where true;
  insert into public.lesson_slots (class_label, dow, t_start, t_end)
  select btrim(e->>'class'), (e->>'dow')::smallint, (e->>'start')::time, (e->>'end')::time
    from jsonb_array_elements(coalesce(p_slots, '[]'::jsonb)) e
   where length(btrim(coalesce(e->>'class', ''))) > 0;
end $$;

-- головний звіт: усе за період, без тестових акаунтів
create or replace function public.admin_analytics(p_token text, p_from date, p_to date) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare f timestamptz; t timestamptz;
begin
  perform public._admin_from(p_token);
  f := (coalesce(p_from, date '2026-12-01'))::timestamp at time zone 'Europe/Kyiv';
  t := (coalesce(p_to, (now() at time zone 'Europe/Kyiv')::date) + 1)::timestamp at time zone 'Europe/Kyiv';
  return (
  with st as (select * from public.students where not test_account),
  act as (
    select a.*, st.class_label, (a.at at time zone 'Europe/Kyiv') as lt,
      exists (select 1 from public.lesson_slots l where l.class_label = st.class_label
               and l.dow = extract(isodow from a.at at time zone 'Europe/Kyiv')
               and (a.at at time zone 'Europe/Kyiv')::time between l.t_start and l.t_end) as in_lesson
    from public.activity a join st on st.id = a.student_id where a.at >= f and a.at < t),
  per as (
    select st.id, st.real_name, st.class_label, st.nickname, st.xp, st.coins, st.created_at, st.last_seen,
      (select count(*) from public.sessions se where se.student_id = st.id) > 0 or st.last_seen is not null as logged_in,
      coalesce(sum(a.secs), 0) as total,
      coalesce(sum(a.secs) filter (where a.in_lesson), 0) as in_lesson,
      coalesce(sum(a.secs) filter (where not a.in_lesson), 0) as outside,
      coalesce(sum(a.secs) filter (where a.kind = 'lesson'), 0) as k_lesson,
      coalesce(sum(a.secs) filter (where a.kind = 'practice'), 0) as k_practice,
      coalesce(sum(a.secs) filter (where a.kind = 'editor'), 0) as k_editor,
      coalesce(sum(a.secs) filter (where a.kind = 'cabinet'), 0) as k_cabinet,
      coalesce(sum(a.secs) filter (where a.kind in ('home', 'other')), 0) as k_other,
      coalesce(sum(a.secs) filter (where a.kind in ('lesson', 'practice', 'editor') and not a.in_lesson), 0) as study_outside,
      count(distinct a.lt::date) as days,
      count(distinct a.lt::date) filter (where not a.in_lesson) as days_outside
    from st left join act a on a.student_id = st.id
    group by st.id, st.real_name, st.class_label, st.nickname, st.xp, st.coins, st.created_at, st.last_seen)
  select jsonb_build_object(
    'from', (f at time zone 'Europe/Kyiv')::date, 'to', ((t at time zone 'Europe/Kyiv')::date - 1), 'generated_at', now(),
    'slots', coalesce((select jsonb_agg(jsonb_build_object('class', class_label, 'dow', dow, 'start', to_char(t_start, 'HH24:MI'), 'end', to_char(t_end, 'HH24:MI')) order by class_label, dow, t_start) from public.lesson_slots), '[]'::jsonb),
    'tasks_total', (select count(*) from public.tasks where active),
    'hw_total', (select count(*) from public.tasks where active and id like 'hw%'),
    'students', coalesce((select jsonb_agg(jsonb_build_object(
        'id', p.id, 'name', p.real_name, 'class', p.class_label, 'nickname', p.nickname, 'xp', p.xp, 'coins', p.coins,
        'registered', p.nickname is not null, 'logged_in', p.logged_in, 'last_seen', p.last_seen,
        'sec_total', p.total, 'sec_in_lesson', p.in_lesson, 'sec_outside', p.outside,
        'sec_lesson_pages', p.k_lesson, 'sec_practice', p.k_practice, 'sec_editor', p.k_editor, 'sec_cabinet', p.k_cabinet, 'sec_other', p.k_other,
        'sec_study_outside', p.study_outside, 'days_active', p.days, 'days_active_outside', p.days_outside,
        'tasks_done', (select count(*) from public.task_done d where d.student_id = p.id and d.done_at >= f and d.done_at < t),
        'hw_done', (select count(*) from public.task_done d where d.student_id = p.id and d.task_id like 'hw%' and d.done_at >= f and d.done_at < t),
        'tasks_done_outside', (select count(*) from public.task_done d where d.student_id = p.id and d.done_at >= f and d.done_at < t
            and not exists (select 1 from public.lesson_slots l where l.class_label = p.class_label
               and l.dow = extract(isodow from d.done_at at time zone 'Europe/Kyiv')
               and (d.done_at at time zone 'Europe/Kyiv')::time between l.t_start and l.t_end)),
        'xp_earned', (select coalesce(sum(greatest(l.d_xp, 0)), 0) from public.ledger l where l.student_id = p.id and l.created_at >= f and l.created_at < t),
        'coins_spent', (select coalesce(sum(-l.d_coins), 0) from public.ledger l where l.student_id = p.id and l.source = 'shop' and l.d_coins < 0 and l.created_at >= f and l.created_at < t),
        'purchases', (select count(*) from public.ledger l where l.student_id = p.id and l.source = 'shop' and l.d_coins < 0 and l.created_at >= f and l.created_at < t)
      ) order by p.class_label, p.real_name) from per p), '[]'::jsonb),
    'daily', coalesce((select jsonb_agg(jsonb_build_object('day', d, 'sec_in_lesson', il, 'sec_outside', ou, 'active_students', n, 'active_outside', no) order by d) from (
        select lt::date d, sum(secs) filter (where in_lesson) il, sum(secs) filter (where not in_lesson) ou,
               count(distinct student_id) n, count(distinct student_id) filter (where not in_lesson) no
        from act group by 1) x), '[]'::jsonb),
    'hours', coalesce((select jsonb_agg(jsonb_build_object('hour', h, 'sec', s) order by h) from (
        select extract(hour from lt)::int h, sum(secs) s from act group by 1) x), '[]'::jsonb),
    'kinds', coalesce((select jsonb_object_agg(kind, s) from (select kind, sum(secs) s from act group by kind) x), '{}'::jsonb)
  ));
end $$;

-- тестовий акаунт видно в адмінці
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
        'blocked', s.blocked, 'hidden', s.hidden, 'test_account', s.test_account, 'last_seen', s.last_seen, 'created_at', s.created_at, 'avatar', s.avatar,
        'badges', (select coalesce(jsonb_agg(sb.badge_id), '[]'::jsonb) from public.student_badges sb where sb.student_id = s.id),
        'items', public._student_items(s.id)
      ) order by s.class_label, s.real_name) from public.students s), '[]'::jsonb),
    'badges', coalesce((select jsonb_agg(to_jsonb(b) order by b.created_at) from public.badges b), '[]'::jsonb),
    'items', coalesce((select jsonb_agg(to_jsonb(i) order by i.sort, i.price) from public.items i), '[]'::jsonb)
  );
end $$;

revoke all on function public.student_ping(text, text, text, integer) from public, anon, authenticated;
revoke all on function public.admin_set_test(text, uuid, boolean) from public, anon, authenticated;
revoke all on function public.admin_save_slots(text, jsonb) from public, anon, authenticated;
revoke all on function public.admin_analytics(text, date, date) from public, anon, authenticated;
grant execute on function public.student_ping(text, text, text, integer) to anon, authenticated;
grant execute on function public.admin_set_test(text, uuid, boolean) to anon, authenticated;
grant execute on function public.admin_save_slots(text, jsonb) to anon, authenticated;
grant execute on function public.admin_analytics(text, date, date) to anon, authenticated;
