-- Етап 35: повітряні тривоги Чорноморська автоматично. База сама питає siren.pp.ua (дзеркало API додатка «Повітряна тривога»).
-- Громада 969 — це місто Чорноморськ; її історія вже містить і тривоги, оголошені на весь Одеський район.
-- Відповідь — останні 20 тривог із точним початком і кінцем, тож пропущені хвилини надолужуються самі.
create extension if not exists pg_net;
create extension if not exists pg_cron;

create table public.air_regions (id integer primary key, title text not null, last_ok timestamptz, last_error text);
insert into public.air_regions (id, title) values (969, 'м. Чорноморськ та Чорноморська територіальна громада');
create table public.air_alarms (
  region_id integer not null references public.air_regions on delete cascade,
  start_at timestamptz not null,
  end_at timestamptz,                      -- null: ще триває
  kind text not null default 'AIR',
  primary key (region_id, start_at, kind)
);
create index air_alarms_time_idx on public.air_alarms (start_at, end_at);
create table public.air_requests (id bigint primary key, region_id integer not null, at timestamptz not null default now());
alter table public.air_regions enable row level security;
alter table public.air_alarms enable row level security;
alter table public.air_requests enable row level security;
revoke all on public.air_regions, public.air_alarms, public.air_requests from public, anon, authenticated;

-- незавершена тривога діє, доки джерело відповідає (плюс 10 хв): якщо воно замовкне, урок не лишиться «під тривогою» назавжди
create or replace function public._air_end(a public.air_alarms) returns timestamptz
language sql stable set search_path = public, extensions
as $$ select coalesce(a.end_at, (select greatest(r.last_ok, a.start_at) + interval '10 minutes' from public.air_regions r where r.id = a.region_id)) $$;

-- розібрати одну відповідь regionHistory
create or replace function public._air_store(p_region integer, p_body jsonb, p_at timestamptz) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  if jsonb_typeof(p_body) is distinct from 'array' then raise exception 'неочікувана відповідь'; end if;
  create temp table if not exists _air (s timestamptz, e timestamptz, k text) on commit drop;
  delete from _air where true;
  insert into _air
  select (x->>'startDate')::timestamptz, case when (x->>'isContinue')::boolean then null else (x->>'endDate')::timestamptz end, coalesce(x->>'alertType', 'AIR')
    from jsonb_array_elements(p_body) g cross join lateral jsonb_array_elements(coalesce(g->'alarms', '[]'::jsonb)) x
   where coalesce(x->>'alertType', 'AIR') <> 'INFO' and x->>'startDate' is not null;
  insert into public.air_alarms as a (region_id, start_at, end_at, kind)
  select distinct on (s, k) p_region, s, e, k from _air order by s, k, e nulls last
  on conflict (region_id, start_at, kind) do update set end_at = excluded.end_at where a.end_at is distinct from excluded.end_at;
  -- відкрита в нас, але вже не в списку джерела: закінчилась, поки зв'язку не було
  update public.air_alarms a set end_at = greatest(a.start_at, coalesce((select min(n.start_at) from public.air_alarms n where n.region_id = a.region_id and n.start_at > a.start_at),
      (select r.last_ok from public.air_regions r where r.id = a.region_id), a.start_at))
   where a.region_id = p_region and a.end_at is null and not exists (select 1 from _air where s = a.start_at and k = a.kind);
  update public.air_regions set last_ok = greatest(coalesce(last_ok, p_at), p_at), last_error = null where id = p_region;
end $$;

-- щохвилини: забрати готові відповіді й поставити нові запити (вночі — раз на 10 хв)
create or replace function public._air_poll() returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare q record; h integer := extract(hour from now() at time zone 'Europe/Kyiv');
begin
  for q in select a.id, a.region_id, r.status_code, r.content, r.error_msg, r.created from public.air_requests a join net._http_response r on r.id = a.id order by a.id loop
    begin
      if q.status_code is distinct from 200 then raise exception '%', coalesce(q.error_msg, 'HTTP ' || q.status_code); end if;
      perform public._air_store(q.region_id, q.content::jsonb, q.created);
    exception when others then update public.air_regions set last_error = left(to_char(now() at time zone 'Europe/Kyiv', 'DD.MM HH24:MI ') || sqlerrm, 200) where id = q.region_id;
    end;
    delete from public.air_requests where id = q.id;
  end loop;
  delete from public.air_requests where at < now() - interval '15 minutes';
  if h between 7 and 20 or extract(minute from now())::integer % 10 = 0 then
    insert into public.air_requests (id, region_id)
    select net.http_get(url := 'https://siren.pp.ua/api/v3/alerts/regionHistory?regionId=' || r.id, headers := '{"User-Agent":"in4matika.org.ua"}'::jsonb, timeout_milliseconds := 10000), r.id from public.air_regions r;
  end if;
end $$;
select cron.schedule('air-alarms', '* * * * *', 'select public._air_poll()');

create or replace function public._in_lesson(p_class text, p_at timestamptz) returns boolean
language sql stable set search_path = public, extensions
as $$ select exists (select 1 from public._day_slots((p_at at time zone 'Europe/Kyiv')::date) l
         where public._norm_class(l.class_label) = public._norm_class(p_class)
           and (p_at at time zone 'Europe/Kyiv')::time between l.t_start and l.t_end)
       and not exists (select 1 from public.lesson_breaks b where p_at >= b.start_at and p_at < public._break_end(b))
       and not exists (select 1 from public.air_alarms a where p_at >= a.start_at and p_at < public._air_end(a)) $$;

-- тривоги різних видів, зведені без повторів
create or replace function public._air_spans(p_from timestamptz) returns table (s timestamptz, e timestamptz)
language sql stable set search_path = public, extensions
as $$ select lower(x), upper(x) from (select unnest(range_agg(tstzrange(a.start_at, greatest(a.start_at, public._air_end(a))))) x
        from public.air_alarms a where a.start_at >= p_from) z where not isempty(x) $$;

create or replace function public.admin_day(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare d date := (now() at time zone 'Europe/Kyiv')::date;
begin
  perform public._admin_from(p_token);
  return jsonb_build_object('now', now(), 'today', d,
    'custom', exists (select 1 from public.lesson_days where day = d),
    'slots', coalesce((select jsonb_agg(jsonb_build_object('class', class_label, 'start', to_char(t_start, 'HH24:MI'), 'end', to_char(t_end, 'HH24:MI')) order by t_start, class_label) from public._day_slots(d)), '[]'::jsonb),
    'open', (select jsonb_build_object('id', b.id, 'start', b.start_at, 'reason', b.reason) from public.lesson_breaks b where b.end_at is null and now() < public._break_end(b) order by b.id desc limit 1),
    'air', jsonb_build_object(
      'open', (select min(a.start_at) from public.air_alarms a where a.end_at is null and now() < public._air_end(a)),
      'ok', (select min(coalesce(r.last_ok, '-infinity')) > now() - interval '25 minutes' from public.air_regions r),
      'last_ok', (select min(r.last_ok) from public.air_regions r), 'error', (select max(r.last_error) from public.air_regions r)),
    'breaks', coalesce((select jsonb_agg(jsonb_build_object('id', z.id, 'auto', z.id is null, 'start', z.s, 'end', z.e, 'open', z.o, 'reason', z.r, 'students', a.n, 'secs', a.c) order by z.s desc)
      from (select b.id, b.start_at s, public._break_end(b) e, b.end_at is null and now() < public._break_end(b) o, b.reason r from public.lesson_breaks b
            union all   -- лише ті тривоги, що зачепили урок
            select null, x.s, x.e, x.e > now(), 'Тривога' from public._air_spans(now() - interval '200 days') x
             where exists (select 1 from generate_series((x.s at time zone 'Europe/Kyiv')::date, (x.e at time zone 'Europe/Kyiv')::date, interval '1 day') g(day)
                             cross join lateral public._day_slots(g.day::date) l
                            where (g.day::date + l.t_start) at time zone 'Europe/Kyiv' < least(x.e, now()) and (g.day::date + l.t_end) at time zone 'Europe/Kyiv' > x.s)) z
      cross join lateral (
        select count(distinct v.student_id) n, coalesce(sum(v.secs), 0) c from public.activity v join public.students st on st.id = v.student_id
         where not st.test_account and v.at >= z.s and v.at < z.e) a), '[]'::jsonb),
    'days', coalesce((select jsonb_agg(jsonb_build_object('day', g.day, 'slots', g.s) order by g.day desc) from (
        select day, jsonb_agg(jsonb_build_object('class', class_label, 'start', to_char(t_start, 'HH24:MI'), 'end', to_char(t_end, 'HH24:MI')) order by t_start, class_label) s
          from public.lesson_days group by day) g), '[]'::jsonb));
end $$;

-- усі тривоги для експорту
create or replace function public.admin_alarms(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  return coalesce((select jsonb_agg(jsonb_build_object('start', s, 'end', e) order by s) from public._air_spans('-infinity')), '[]'::jsonb);
end $$;

do $$
declare fn text;
begin
  foreach fn in array array['_air_end(public.air_alarms)', '_air_store(integer, jsonb, timestamptz)', '_air_poll()', '_air_spans(timestamptz)'] loop
    execute 'revoke all on function public.' || fn || ' from public, anon, authenticated';
  end loop;
  revoke all on function public.admin_alarms(text) from public, anon, authenticated;
  grant execute on function public.admin_alarms(text) to anon, authenticated;
end $$;
