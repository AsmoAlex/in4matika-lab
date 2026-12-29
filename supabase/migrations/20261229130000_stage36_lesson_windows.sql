-- Етап 36: швидка аналітика. Проміжки «справді йшов урок» (розклад мінус тривоги й скасування) рахуються наперед,
-- а _in_lesson лише шукає в них за індексом. Оновлюються після зміни розкладу, перерв, тривог і щохвилини для останніх днів.
create table public.lesson_windows (day date not null, class_norm text not null, s timestamptz not null, e timestamptz not null);
create index lesson_windows_idx on public.lesson_windows (class_norm, s, e);
alter table public.lesson_windows enable row level security;
revoke all on public.lesson_windows from public, anon, authenticated;

-- без set search_path ці функції вбудовуються в запит, а не викликаються на кожен рядок
create or replace function public._norm_class(p text) returns text
language sql immutable
as $$ select upper(translate(regexp_replace(coalesce(p, ''), '[\s\-–]', '', 'g'), 'ABCEHKMOPTXabcehkmoptx', 'АВСЕНКМОРТХАВСЕНКМОРТХ')) $$;
create or replace function public._in_lesson(p_class text, p_at timestamptz) returns boolean
language sql stable
as $$ select exists (select 1 from public.lesson_windows w where w.class_norm = public._norm_class(p_class) and w.s <= p_at and w.e > p_at) $$;
alter function public._norm_class(text) reset all;
alter function public._in_lesson(text, timestamptz) reset all;

create or replace function public._windows_refresh(p_from date default null) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare d0 date := coalesce(p_from, least((select (min(at) at time zone 'Europe/Kyiv')::date from public.activity), (now() at time zone 'Europe/Kyiv')::date - 14, date '2026-12-01'));
        d1 date := (now() at time zone 'Europe/Kyiv')::date + 30; blocked tstzmultirange;
begin
  perform pg_advisory_xact_lock(hashtext('lesson_windows'));
  select range_agg(r) into blocked from (
    select tstzrange(b.start_at, public._break_end(b)) r from public.lesson_breaks b
    union all
    select tstzrange(a.start_at, greatest(a.start_at, public._air_end(a))) from public.air_alarms a
     where a.end_at is null or a.end_at > d0::timestamp at time zone 'Europe/Kyiv') x;
  delete from public.lesson_windows where day >= d0;
  insert into public.lesson_windows (day, class_norm, s, e)
  select w.day, w.c, lower(u), upper(u) from (
    select g.day::date as day, public._norm_class(l.class_label) c,
           tstzmultirange(tstzrange((g.day::date + l.t_start) at time zone 'Europe/Kyiv', (g.day::date + l.t_end) at time zone 'Europe/Kyiv')) - coalesce(blocked, '{}'::tstzmultirange) m
      from generate_series(d0, d1, interval '1 day') g(day) cross join lateral public._day_slots(g.day::date) l) w
    cross join lateral unnest(w.m) u;
end $$;

create or replace function public._windows_trg() returns trigger
language plpgsql security definer set search_path = public, extensions
as $$ begin perform public._windows_refresh(); return null; end $$;
create trigger windows_slots after insert or update or delete on public.lesson_slots for each statement execute function public._windows_trg();
create trigger windows_days after insert or update or delete on public.lesson_days for each statement execute function public._windows_trg();
create trigger windows_breaks after insert or update or delete on public.lesson_breaks for each statement execute function public._windows_trg();
create trigger windows_air after insert or update or delete on public.air_alarms for each statement execute function public._windows_trg();

-- тривога, що триває, і зміна доби: останні два дні — щохвилини
select cron.schedule('lesson-windows', '* * * * *', $c$select public._windows_refresh((now() at time zone 'Europe/Kyiv')::date - 1)$c$);

do $$
begin
  revoke all on function public._windows_refresh(date) from public, anon, authenticated;
  revoke all on function public._windows_trg() from public, anon, authenticated;
end $$;
select public._windows_refresh();
