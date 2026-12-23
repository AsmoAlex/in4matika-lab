-- Етап 22: «Повідомити вчителю про проблему».
-- Коли в учня багато разів поспіль не виходить завдання, сайт сам записує це в журнал (sent_at порожній),
-- а учень може додати коментар — тоді вчитель бачить сповіщення в адмінці.
create table public.problem_reports (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students on delete cascade,
  item text not null check (item ~ '^[A-Za-z0-9_-]{1,40}$'),
  title text not null default '' check (length(title) <= 160),
  page text not null default '' check (page = '' or page ~ '^[A-Za-z0-9_][A-Za-z0-9_./#-]{0,79}$'),
  fails integer not null default 0 check (fails between 0 and 9999),
  errors jsonb not null default '[]'::jsonb,
  code text not null default '' check (length(code) <= 4000),
  device text not null default '' check (length(device) <= 40),
  comment text not null default '' check (length(comment) <= 1000),
  status text not null default 'new' check (status in ('new', 'read', 'done')),
  sent_at timestamptz,
  solved_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index problem_reports_open_idx on public.problem_reports (student_id, item) where status <> 'done';
create index problem_reports_time_idx on public.problem_reports (updated_at desc);
alter table public.problem_reports enable row level security;
revoke all on public.problem_reports from anon, authenticated;

-- p_send = false: журнал сам фіксує труднощі; true: учень натиснув «Надіслати» (коментар необов'язковий)
create or replace function public.student_problem(p_token text, p_item text, p_title text default '', p_page text default '', p_fails integer default 0,
  p_errors jsonb default '[]'::jsonb, p_code text default '', p_device text default '', p_comment text default '', p_send boolean default false) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students; r public.problem_reports; er jsonb; c text := left(btrim(coalesce(p_comment, '')), 500); pg text := coalesce(p_page, ''); d0 timestamptz;
begin
  s := public._student_from(p_token);
  perform 1 from public.students where id = s.id for update;
  if coalesce(p_item, '') !~ '^[A-Za-z0-9_-]{1,40}$' then raise exception 'Невідоме завдання.' using errcode = 'P0001', hint = 'item'; end if;
  if pg !~ '^[A-Za-z0-9_][A-Za-z0-9_./#-]{0,79}$' then pg := ''; end if;
  select coalesce(jsonb_agg(left(v, 300) order by o), '[]'::jsonb) into er
    from (select v, o from jsonb_array_elements_text(case when jsonb_typeof(p_errors) = 'array' then p_errors else '[]'::jsonb end) with ordinality q(v, o) order by o limit 5) q;
  d0 := date_trunc('day', now() at time zone 'Europe/Kyiv') at time zone 'Europe/Kyiv';
  select * into r from public.problem_reports where student_id = s.id and item = p_item and status <> 'done';
  if r.id is null and (select count(*) from public.problem_reports where student_id = s.id and created_at >= d0) >= 30 then
    raise exception 'Сьогодні вже багато повідомлень. Напиши вчителю завтра.' using errcode = 'P0001', hint = 'limit';
  end if;
  if p_send and r.sent_at > now() - interval '20 seconds' then
    raise exception 'Повідомлення щойно надіслано. Зачекай трохи.' using errcode = 'P0001', hint = 'limit';
  end if;
  if r.id is null then
    insert into public.problem_reports (student_id, item, title, page, fails, errors, code, device, comment, sent_at)
    values (s.id, p_item, left(coalesce(p_title, ''), 160), pg, least(greatest(coalesce(p_fails, 0), 0), 9999), er, left(coalesce(p_code, ''), 4000), left(coalesce(p_device, ''), 40),
      case when p_send then c else '' end, case when p_send then now() end) returning * into r;
  else
    update public.problem_reports set title = left(coalesce(p_title, ''), 160), page = pg, fails = greatest(fails, least(greatest(coalesce(p_fails, 0), 0), 9999)),
      errors = er, code = left(coalesce(p_code, ''), 4000), device = left(coalesce(p_device, ''), 40), solved_at = null, updated_at = now(),
      comment = case when p_send and c <> '' then right(case when comment = '' then c else comment || E'\n' || c end, 1000) else comment end,
      sent_at = case when p_send then now() else sent_at end, status = case when p_send then 'new' else status end
    where id = r.id returning * into r;
  end if;
  return jsonb_build_object('ok', true, 'sent', r.sent_at is not null);
end $$;

-- завдання зрештою вийшло: вчитель бачить, що допомога вже не потрібна
create or replace function public.student_problem_solved(p_token text, p_item text) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students;
begin
  s := public._student_from(p_token);
  update public.problem_reports set solved_at = now() where student_id = s.id and item = p_item and status <> 'done' and solved_at is null;
end $$;

create or replace function public.admin_problems(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  return coalesce((select jsonb_agg(to_jsonb(x) order by x.at desc) from (
    select p.id, p.student_id, s.real_name as student, s.nickname, s.class_label as class, s.test_account as test, p.item, p.title, p.page, p.fails, p.errors, p.code, p.device,
           p.comment, p.status, p.sent_at, p.solved_at, p.created_at, coalesce(p.sent_at, p.updated_at) as at
      from public.problem_reports p join public.students s on s.id = p.student_id
     order by (p.sent_at is not null and p.status <> 'done') desc, p.updated_at desc limit 400) x), '[]'::jsonb);
end $$;

create or replace function public.admin_problems_new(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  return (select jsonb_build_object('n', count(*), 'last', max(p.sent_at),
      'who', (array_agg(s.real_name order by p.sent_at desc))[1], 'title', (array_agg(p.title order by p.sent_at desc))[1])
    from public.problem_reports p join public.students s on s.id = p.student_id where p.sent_at is not null and p.status = 'new');
end $$;

create or replace function public.admin_problem_set(p_token text, p_id uuid, p_status text) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  if p_status not in ('new', 'read', 'done') then raise exception 'Невідомий статус.' using errcode = 'P0001'; end if;
  if p_status <> 'done' and exists (select 1 from public.problem_reports a join public.problem_reports b on b.student_id = a.student_id and b.item = a.item and b.id <> a.id and b.status <> 'done' where a.id = p_id and a.status = 'done') then
    raise exception 'У цього учня вже є новіший запис про це саме завдання.' using errcode = 'P0001';
  end if;
  update public.problem_reports set status = p_status where id = p_id;
  if not found then raise exception 'Запис не знайдено.' using errcode = 'P0001'; end if;
end $$;

create or replace function public.admin_problem_delete(p_token text, p_id uuid) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  delete from public.problem_reports where id = p_id;
end $$;

do $$
declare fn text;
begin
  foreach fn in array array['student_problem(text, text, text, text, integer, jsonb, text, text, text, boolean)', 'student_problem_solved(text, text)',
      'admin_problems(text)', 'admin_problems_new(text)', 'admin_problem_set(text, uuid, text)', 'admin_problem_delete(text, uuid)'] loop
    execute 'revoke all on function public.' || fn || ' from public, anon, authenticated';
    execute 'grant execute on function public.' || fn || ' to anon, authenticated';
  end loop;
end $$;
