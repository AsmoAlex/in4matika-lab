-- Етап 34: «уроку немає» (тривога, світло, канікули) і розклад на окремий день (скорочені уроки).
-- Розклад застосовується під час читання звіту, тож зміни діють і заднім числом. Активність пишеться як завжди:
-- поки урок скасовано, вона рахується «поза уроком».
create table public.lesson_breaks (
  id bigserial primary key,
  start_at timestamptz not null,
  end_at timestamptz check (end_at is null or end_at > start_at),   -- null: триває, але не довше кінця того самого дня
  reason text not null default 'Тривога' check (char_length(reason) between 1 and 60),
  created_at timestamptz not null default now()
);
create table public.lesson_days (         -- рядки на дату замінюють тижневий розклад цього дня
  id bigserial primary key,
  day date not null,
  class_label text not null,
  t_start time not null,
  t_end time not null check (t_end > t_start)
);
create index lesson_days_day_idx on public.lesson_days (day);
alter table public.lesson_breaks enable row level security;
alter table public.lesson_days enable row level security;
revoke all on public.lesson_breaks, public.lesson_days from public, anon, authenticated;

create or replace function public._break_end(b public.lesson_breaks) returns timestamptz
language sql stable set search_path = public, extensions
as $$ select coalesce(b.end_at, (((b.start_at at time zone 'Europe/Kyiv')::date + 1)::timestamp at time zone 'Europe/Kyiv')) $$;

create or replace function public._day_slots(p_day date) returns table (class_label text, t_start time, t_end time)
language sql stable set search_path = public, extensions
as $$ select d.class_label, d.t_start, d.t_end from public.lesson_days d where d.day = p_day
      union all
      select l.class_label, l.t_start, l.t_end from public.lesson_slots l
       where l.dow = extract(isodow from p_day) and not exists (select 1 from public.lesson_days d where d.day = p_day) $$;

create or replace function public._in_lesson(p_class text, p_at timestamptz) returns boolean
language sql stable set search_path = public, extensions
as $$ select exists (select 1 from public._day_slots((p_at at time zone 'Europe/Kyiv')::date) l
         where public._norm_class(l.class_label) = public._norm_class(p_class)
           and (p_at at time zone 'Europe/Kyiv')::time between l.t_start and l.t_end)
       and not exists (select 1 from public.lesson_breaks b where p_at >= b.start_at and p_at < public._break_end(b)) $$;

-- стан для адмінки: що зараз, розклад на сьогодні, перерви (з активністю учнів під час них) і особливі дні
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
    'breaks', coalesce((select jsonb_agg(jsonb_build_object('id', b.id, 'start', b.start_at, 'end', public._break_end(b), 'open', b.end_at is null and now() < public._break_end(b), 'reason', b.reason,
        'students', a.n, 'secs', a.s) order by b.start_at desc)
      from public.lesson_breaks b cross join lateral (
        select count(distinct x.student_id) n, coalesce(sum(x.secs), 0) s from public.activity x join public.students st on st.id = x.student_id
         where not st.test_account and x.at >= b.start_at and x.at < public._break_end(b)) a), '[]'::jsonb),
    'days', coalesce((select jsonb_agg(jsonb_build_object('day', g.day, 'slots', g.s) order by g.day desc) from (
        select day, jsonb_agg(jsonb_build_object('class', class_label, 'start', to_char(t_start, 'HH24:MI'), 'end', to_char(t_end, 'HH24:MI')) order by t_start, class_label) s
          from public.lesson_days group by day) g), '[]'::jsonb));
end $$;

-- перемикач: увімкнути «уроку немає» зараз або повернути урок
create or replace function public.admin_break(p_token text, p_on boolean, p_reason text default 'Тривога') returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  if p_on then
    if not exists (select 1 from public.lesson_breaks b where b.end_at is null and now() < public._break_end(b)) then
      insert into public.lesson_breaks (start_at, reason) values (now(), coalesce(nullif(left(btrim(p_reason), 60), ''), 'Тривога'));
    end if;
  else
    delete from public.lesson_breaks b where b.end_at is null and b.start_at >= now() - interval '5 seconds';   -- натиснули випадково
    update public.lesson_breaks b set end_at = now() where b.end_at is null and now() < public._break_end(b);
  end if;
  return public.admin_day(p_token);
end $$;

-- додати або виправити перерву (час київський); порожній кінець — ще триває
create or replace function public.admin_break_save(p_token text, p_id bigint, p_start timestamp, p_end timestamp, p_reason text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare r text := coalesce(nullif(left(btrim(p_reason), 60), ''), 'Тривога');
begin
  perform public._admin_from(p_token);
  if p_start is null or p_end <= p_start then raise exception 'Кінець має бути пізніше за початок.' using errcode = 'P0001'; end if;
  if p_id is null then
    insert into public.lesson_breaks (start_at, end_at, reason) values (p_start at time zone 'Europe/Kyiv', p_end at time zone 'Europe/Kyiv', r);
  else
    update public.lesson_breaks set start_at = p_start at time zone 'Europe/Kyiv', end_at = p_end at time zone 'Europe/Kyiv', reason = r where id = p_id;
    if not found then raise exception 'Запис не знайдено.' using errcode = 'P0001'; end if;
  end if;
  return public.admin_day(p_token);
end $$;

create or replace function public.admin_break_delete(p_token text, p_id bigint) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  delete from public.lesson_breaks where id = p_id;
  return public.admin_day(p_token);
end $$;

-- розклад на окремий день; порожній список повертає звичайний тижневий
create or replace function public.admin_save_day(p_token text, p_day date, p_slots jsonb) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  if p_day is null then raise exception 'Вкажіть дату.' using errcode = 'P0001'; end if;
  delete from public.lesson_days where day = p_day;
  insert into public.lesson_days (day, class_label, t_start, t_end)
  select p_day, btrim(e->>'class'), (e->>'start')::time, (e->>'end')::time from jsonb_array_elements(coalesce(p_slots, '[]'::jsonb)) e
   where length(btrim(coalesce(e->>'class', ''))) > 0;
  return public.admin_day(p_token);
end $$;

-- скорочені уроки 29.12 і 31.12; класи — у тому порядку, в якому вони йдуть у звичайному розкладі цього дня
insert into public.lesson_days (day, class_label, t_start, t_end)
select d.day, l.class_label, s.a, s.b
  from (values (date '2026-12-29'), (date '2026-12-31')) d(day)
  join lateral (select class_label, row_number() over (order by t_start) n from public.lesson_slots where dow = extract(isodow from d.day)) l on true
  join (values (1, time '12:45', time '13:15'), (2, time '13:25', time '13:55'), (3, time '14:00', time '14:30')) s(n, a, b) on s.n = l.n;
-- тривога 29.12 від початку першого уроку; завершує вчитель перемикачем
insert into public.lesson_breaks (start_at, reason) values (timestamp '2026-12-29 12:45' at time zone 'Europe/Kyiv', 'Тривога');

do $$
declare fn text;
begin
  foreach fn in array array['_break_end(public.lesson_breaks)', '_day_slots(date)'] loop
    execute 'revoke all on function public.' || fn || ' from public, anon, authenticated';
  end loop;
  foreach fn in array array['admin_day(text)', 'admin_break(text, boolean, text)', 'admin_break_save(text, bigint, timestamp, timestamp, text)', 'admin_break_delete(text, bigint)', 'admin_save_day(text, date, jsonb)'] loop
    execute 'revoke all on function public.' || fn || ' from public, anon, authenticated';
    execute 'grant execute on function public.' || fn || ' to anon, authenticated';
  end loop;
end $$;
