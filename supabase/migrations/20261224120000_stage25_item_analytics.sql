-- Етап 25: аналітика кожного завдання й кожної гри.
-- Досі гра залишала слід лише тоді, коли її пройдено. Тепер фіксуємо й початок, невдачі до першого успіху та активний час —
-- по днях, щоб працював фільтр дат. Завдання практичних мають початок у task_drafts, тож для них це лише невдачі й час.
create table public.item_stats (
  student_id uuid not null references public.students on delete cascade,
  item text not null check (item ~ '^[A-Za-z0-9_-]{1,40}$'),
  day date not null,
  starts integer not null default 0,
  fails integer not null default 0,   -- лише до першого успіху
  secs integer not null default 0,
  first_at timestamptz not null default now(),
  last_at timestamptz not null default now(),
  primary key (student_id, item, day)
);
create index item_stats_item_idx on public.item_stats (item, day);
alter table public.item_stats enable row level security;
revoke all on public.item_stats from anon, authenticated;

create or replace function public.student_item(p_token text, p_item text, p_starts integer default 0, p_fails integer default 0, p_secs integer default 0) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare sid uuid; d date := (now() at time zone 'Europe/Kyiv')::date; ok boolean;
  a integer := least(greatest(coalesce(p_starts, 0), 0), 20); f integer := least(greatest(coalesce(p_fails, 0), 0), 100); n integer := least(greatest(coalesce(p_secs, 0), 0), 300);
begin
  select s.student_id into sid from public.sessions s join public.students st on st.id = s.student_id
   where s.token_hash = public._hash(coalesce(p_token, '')) and s.expires_at > now() and not st.blocked;
  if sid is null or a + f + n = 0 then return; end if;
  if not exists (select 1 from public.tasks where id = p_item union all select 1 from public.games where id = p_item) then return; end if;
  select exists (select 1 from public.task_done where student_id = sid and task_id = p_item and done_at < now() - interval '15 seconds')
      or exists (select 1 from public.game_results where student_id = sid and game_id = p_item and first_at < now() - interval '15 seconds') into ok;   -- 15 с: останні невдачі можуть прийти одразу після успіху
  if ok then f := 0; end if;
  insert into public.item_stats as i (student_id, item, day, starts, fails, secs) values (sid, p_item, d, a, f, n)
  on conflict (student_id, item, day) do update set starts = least(i.starts + a, 9999), fails = least(i.fails + f, 9999), secs = least(i.secs + n, 86400), last_at = now();
end $$;

-- один рядок = один учень і одне завдання чи гра; самі показники рахує адмінка
create or replace function public.admin_items(p_token text, p_from date default null, p_to date default null) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare d1 date := coalesce(p_from, date '2026-12-15'); d2 date := coalesce(p_to, (now() at time zone 'Europe/Kyiv')::date); f timestamptz; t timestamptz;
begin
  perform public._admin_from(p_token);
  f := d1::timestamp at time zone 'Europe/Kyiv'; t := (d2 + 1)::timestamp at time zone 'Europe/Kyiv';
  return (
  with st as (select id, class_label from public.students where not test_account),
  raw as (
    select d.student_id sid, d.task_id item, false track, d.started_at a, d.updated_at z, null::timestamptz done, null::integer plays, null::integer stars,
           (d.stats->>'runs')::integer runs, (d.stats->>'ms')::bigint ms, null::integer fails, null::integer secs, null::text why, false hard, 0 prizes
      from public.task_drafts d
    union all
    select d.student_id, d.task_id, false, coalesce(d.started_at, d.done_at), d.done_at, d.done_at, null, null, (d.stats->>'runs')::integer, (d.stats->>'ms')::bigint, null, null, null, false, 0
      from public.task_done d
    union all
    select r.student_id, r.game_id, false, r.first_at, r.updated_at, r.first_at, r.plays, r.stars::integer, null, null, null, null, null, false, 0 from public.game_results r
    union all
    select i.student_id, i.item, bool_or(i.starts > 0), min(i.first_at), max(i.last_at), null, null, null, null, null, sum(i.fails)::integer, sum(i.secs)::integer, null, false, 0
      from public.item_stats i where i.day between d1 and d2 group by 1, 2
    union all
    select p.student_id, p.item, false, min(p.created_at), max(p.updated_at), null, null, null, null, null, max(p.fails), null,
           (array_agg(p.errors->>0 order by p.updated_at desc))[1], true, 0
      from public.problem_reports p group by 1, 2
    union all
    select z.student_id, 'lab-claw', false, min(z.at), max(z.at), null, null, null, null, null, null, null, null, false, count(*)::integer from public.student_prizes z group by 1),
  m as (
    select raw.sid, raw.item, bool_or(track) track, min(a) a, max(z) z, min(done) done, max(plays) plays, max(stars) stars, max(runs) runs, max(ms) ms, max(fails) fails, max(secs) secs, max(why) why,
           bool_or(hard) hard, max(prizes) prizes
      from raw group by 1, 2),
  w as (select m.*, public._in_lesson(st.class_label, m.a) il from m join st on st.id = m.sid where m.a < t and m.z >= f)
  select jsonb_build_object(
    'now', now(),
    'since', (select min(first_at) from public.item_stats),
    'items', coalesce((select jsonb_agg(x order by x.ls, x.sort, x.id) from (
        select q.*, l.title lesson_title, l.kind lesson_kind, l.sort ls, l.open from (
          select id, lesson, title, xp, coins, sort, 'task' as type from public.tasks where active
          union all select id, lesson, title, xp, coins, sort, 'game' from public.games where active) q join public.lessons l on l.id = q.lesson) x), '[]'::jsonb),
    'rows', coalesce((select jsonb_agg(jsonb_build_object('s', sid, 'i', item, 'tr', track, 'a', a, 'z', z, 'done', case when done < t then done end, 'plays', plays, 'stars', stars, 'runs', runs, 'ms', ms,
        'fails', fails, 'secs', secs, 'why', why, 'hard', hard, 'prizes', prizes, 'il', il)) from w), '[]'::jsonb),
    'opened', coalesce((select jsonb_agg(jsonb_build_object('s', sid, 'l', page)) from (
        select distinct a.student_id sid, a.page from public.activity a join st on st.id = a.student_id join public.lessons l on l.id = a.page where a.at >= f and a.at < t) o), '[]'::jsonb)));
end $$;

do $$
declare fn text;
begin
  foreach fn in array array['student_item(text, text, integer, integer, integer)', 'admin_items(text, date, date)'] loop
    execute 'revoke all on function public.' || fn || ' from public, anon, authenticated';
    execute 'grant execute on function public.' || fn || ' to anon, authenticated';
  end loop;
end $$;
