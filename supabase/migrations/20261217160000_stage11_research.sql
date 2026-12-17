-- Етап 11: дослідницька аналітика — розклад 7-х класів, швидкість виконання завдань, пристрої,
-- події магазину, стать (вказує вчитель), реакція на стимули.

-- клас «7A» (латиниця) і «7А» (кирилиця) — один клас
create or replace function public._norm_class(p text) returns text
language sql immutable set search_path = public, extensions
as $$ select upper(translate(regexp_replace(coalesce(p, ''), '[\s\-–]', '', 'g'), 'ABCEHKMOPTXabcehkmoptx', 'АВСЕНКМОРТХАВСЕНКМОРТХ')) $$;

create or replace function public._in_lesson(p_class text, p_at timestamptz) returns boolean
language sql stable set search_path = public, extensions
as $$ select exists (select 1 from public.lesson_slots l
         where public._norm_class(l.class_label) = public._norm_class(p_class)
           and l.dow = extract(isodow from p_at at time zone 'Europe/Kyiv')
           and (p_at at time zone 'Europe/Kyiv')::time between l.t_start and l.t_end) $$;

-- розклад І семестру (вт/чт)
delete from public.lesson_slots where true;
insert into public.lesson_slots (class_label, dow, t_start, t_end) values
  ('7А', 2, '15:25', '16:05'), ('7Б', 2, '16:10', '16:50'), ('7В', 2, '16:55', '17:35'),
  ('7А', 4, '12:05', '12:45'), ('7Б', 4, '13:40', '14:20'), ('7В', 4, '14:30', '15:10');

-- стать — вказує вчитель (для гендерного розрізу)
alter table public.students add column gender text check (gender in ('m', 'f'));

-- пристрій для кожного сигналу активності
alter table public.activity add column device text not null default '';

-- коли учень почав завдання (перше збереження) — для швидкості виконання
alter table public.task_drafts add column started_at timestamptz not null default now();
alter table public.task_done add column started_at timestamptz;

-- події (магазин тощо)
create table public.events (
  id bigserial primary key,
  student_id uuid not null references public.students on delete cascade,
  at timestamptz not null default now(),
  type text not null,
  ref text not null default '',
  device text not null default ''
);
create index events_student_idx on public.events (student_id, at desc);
create index events_type_idx on public.events (type, at desc);
alter table public.events enable row level security;

create or replace function public._dev(p text) returns text
language sql immutable set search_path = public, extensions
as $$ select case when split_part(coalesce(p, ''), ':', 1) in ('phone', 'tablet', 'desktop') then left(p, 40) else '' end $$;

drop function if exists public.student_ping(text, text, text, integer);
create or replace function public.student_ping(p_token text, p_kind text, p_page text, p_secs integer, p_dev text default '') returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare sid uuid; last timestamptz; n integer;
begin
  select s.student_id into sid from public.sessions s
   where s.token_hash = public._hash(coalesce(p_token, '')) and s.expires_at > now() and s.student_id is not null;
  if sid is null then return; end if;
  select max(a.at) into last from public.activity a where a.student_id = sid and a.at > now() - interval '2 minutes';
  n := least(greatest(coalesce(p_secs, 0), 0), 35);
  if last is not null then n := least(n, floor(extract(epoch from now() - last))::integer); end if;
  if n < 1 then return; end if;
  insert into public.activity (student_id, kind, page, secs, device)
  values (sid, case when p_kind in ('home', 'cabinet', 'lesson', 'practice', 'editor') then p_kind else 'other' end,
          left(coalesce(p_page, ''), 60), n, public._dev(p_dev));
  update public.students set last_seen = now() where id = sid;
end $$;

-- пачка подій з кабінету: [{type, ref}], не більше 50 за раз і 600 за добу
create or replace function public.student_events(p_token text, p_events jsonb, p_dev text default '') returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare sid uuid;
begin
  select s.student_id into sid from public.sessions s
   where s.token_hash = public._hash(coalesce(p_token, '')) and s.expires_at > now() and s.student_id is not null;
  if sid is null or jsonb_typeof(p_events) <> 'array' then return; end if;
  if (select count(*) from public.events where student_id = sid and at > now() - interval '1 day') > 600 then return; end if;
  insert into public.events (student_id, type, ref, device)
  select sid, e->>'type', left(coalesce(e->>'ref', ''), 60), public._dev(p_dev)
    from (select e from jsonb_array_elements(p_events) e limit 50) x
   where e->>'type' in ('shop_open', 'shop_cat', 'item_seen', 'item_tap', 'item_want', 'buy_open', 'buy_cancel', 'wear', 'tab', 'photo', 'lb_view');
end $$;

-- старт завдання фіксується першим збереженням (started_at — default now() при вставці)
create or replace function public.student_task_done(p_token text, p_task text, p_stats jsonb) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare
  s public.students; t public.tasks;
  len integer := coalesce((p_stats->>'len')::integer, 0);
  typed integer := coalesce((p_stats->>'typed')::integer, 0);
  pastes integer := coalesce((p_stats->>'pastes')::integer, 0);
  ms bigint := coalesce((p_stats->>'ms')::bigint, 0);
  lvl0 integer; first boolean; st0 timestamptz;
begin
  s := public._student_from(p_token);
  select * into t from public.tasks where id = p_task;
  if not found then
    raise exception 'Такого завдання немає.' using errcode = 'P0001', hint = 'task';
  end if;
  if not public._lesson_open(t.lesson) then
    raise exception 'Цей урок поки що закритий вчителем.' using errcode = 'P0001', hint = 'closed';
  end if;
  if not t.active then
    raise exception 'Це завдання поки що вимкнене вчителем.' using errcode = 'P0001', hint = 'closed';
  end if;
  if exists (select 1 from public.task_done where student_id = s.id and task_id = t.id) then
    return jsonb_build_object('awarded', false, 'already', true, 'me', public._student_card(s.id, false) || jsonb_build_object('coins', s.coins));
  end if;
  if pastes > 0 or len < 1 or typed < len * 0.6 or ms < len * 65 then
    raise exception 'Схоже, код не набраний вручну. Перепиши його сам — і нагорода твоя!' using errcode = 'P0001', hint = 'typed';
  end if;
  if exists (select 1 from public.task_done where student_id = s.id and done_at > now() - interval '5 seconds') then
    raise exception 'Не так швидко 🙂 Спробуй ще раз за мить.' using errcode = 'P0001', hint = 'rate';
  end if;
  lvl0 := public.level_of(s.xp);
  first := not exists (select 1 from public.task_done where student_id = s.id);
  select started_at into st0 from public.task_drafts where student_id = s.id and task_id = t.id;
  insert into public.task_done (student_id, task_id, stats, xp, coins, started_at)
  values (s.id, t.id, jsonb_build_object('len', len, 'typed', typed, 'ms', ms,
            'runs', coalesce((p_stats->>'runs')::integer, 0), 'tries', coalesce((p_stats->>'tries')::integer, 0)), t.xp, t.coins, coalesce(st0, now()));
  perform public._award(s.id, t.xp, t.coins, 'Завдання: ' || t.title, 'task');
  if first then
    insert into public.student_badges (student_id, badge_id, reason)
    values (s.id, 'first-print', 'Перше виконане завдання') on conflict do nothing;
  end if;
  select * into s from public.students where id = s.id;
  return jsonb_build_object('awarded', true, 'xp', t.xp, 'coins', t.coins,
    'level_before', lvl0, 'level_after', public.level_of(s.xp), 'first_badge', first,
    'me', public._student_card(s.id, false) || jsonb_build_object('coins', s.coins));
end $$;

create or replace function public.admin_set_gender(p_token text, p_students uuid[], p_gender text) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  if p_gender is not null and p_gender not in ('m', 'f') then raise exception 'Стать: m, f або порожньо.' using errcode = 'P0001'; end if;
  update public.students set gender = p_gender where id = any(p_students);
end $$;

-- ---------- головний звіт ----------
create or replace function public.admin_analytics(p_token text, p_from date, p_to date) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare f timestamptz; t timestamptz;
begin
  perform public._admin_from(p_token);
  f := (coalesce(p_from, date '2026-12-15'))::timestamp at time zone 'Europe/Kyiv';
  t := (coalesce(p_to, (now() at time zone 'Europe/Kyiv')::date) + 1)::timestamp at time zone 'Europe/Kyiv';
  return (
  with st as (select * from public.students where not test_account),
  act as (
    select a.*, st.class_label, (a.at at time zone 'Europe/Kyiv') as lt, public._in_lesson(st.class_label, a.at) as in_lesson,
           split_part(a.device, ':', 1) as dtype
    from public.activity a join st on st.id = a.student_id where a.at >= f and a.at < t),
  per as (
    select st.id, st.real_name, st.class_label, st.nickname, st.gender, st.xp, st.coins, st.created_at, st.last_seen,
      (st.last_seen is not null) as logged_in,
      coalesce(sum(a.secs), 0) as total,
      coalesce(sum(a.secs) filter (where a.in_lesson), 0) as in_lesson,
      coalesce(sum(a.secs) filter (where not a.in_lesson), 0) as outside,
      coalesce(sum(a.secs) filter (where a.kind = 'lesson'), 0) as k_lesson,
      coalesce(sum(a.secs) filter (where a.kind = 'practice'), 0) as k_practice,
      coalesce(sum(a.secs) filter (where a.kind = 'editor'), 0) as k_editor,
      coalesce(sum(a.secs) filter (where a.kind = 'cabinet'), 0) as k_cabinet,
      coalesce(sum(a.secs) filter (where a.kind in ('home', 'other')), 0) as k_other,
      coalesce(sum(a.secs) filter (where a.kind in ('lesson', 'practice', 'editor') and not a.in_lesson), 0) as study_outside,
      coalesce(sum(a.secs) filter (where a.dtype = 'phone'), 0) as d_phone,
      coalesce(sum(a.secs) filter (where a.dtype = 'tablet'), 0) as d_tablet,
      coalesce(sum(a.secs) filter (where a.dtype = 'desktop'), 0) as d_desktop,
      count(distinct a.lt::date) as days,
      count(distinct a.lt::date) filter (where not a.in_lesson) as days_outside,
      max(a.at) as last_active
    from st left join act a on a.student_id = st.id
    group by st.id, st.real_name, st.class_label, st.nickname, st.gender, st.xp, st.coins, st.created_at, st.last_seen)
  select jsonb_build_object(
    'from', (f at time zone 'Europe/Kyiv')::date, 'to', ((t at time zone 'Europe/Kyiv')::date - 1), 'generated_at', now(),
    'slots', coalesce((select jsonb_agg(jsonb_build_object('class', class_label, 'dow', dow, 'start', to_char(t_start, 'HH24:MI'), 'end', to_char(t_end, 'HH24:MI')) order by class_label, dow, t_start) from public.lesson_slots), '[]'::jsonb),
    'tasks_total', (select count(*) from public.tasks where active),
    'hw_total', (select count(*) from public.tasks where active and id like 'hw%'),
    'task_list', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'title', title, 'lesson', lesson, 'sort', sort) order by sort) from public.tasks), '[]'::jsonb),
    'students', coalesce((select jsonb_agg(jsonb_build_object(
        'id', p.id, 'name', p.real_name, 'class', p.class_label, 'nickname', p.nickname, 'gender', p.gender, 'xp', p.xp, 'coins', p.coins,
        'registered', p.nickname is not null, 'logged_in', p.logged_in, 'last_seen', p.last_seen, 'last_active', p.last_active,
        'sec_total', p.total, 'sec_in_lesson', p.in_lesson, 'sec_outside', p.outside,
        'sec_lesson_pages', p.k_lesson, 'sec_practice', p.k_practice, 'sec_editor', p.k_editor, 'sec_cabinet', p.k_cabinet, 'sec_other', p.k_other,
        'sec_study_outside', p.study_outside, 'sec_phone', p.d_phone, 'sec_tablet', p.d_tablet, 'sec_desktop', p.d_desktop,
        'days_active', p.days, 'days_active_outside', p.days_outside,
        'tasks', coalesce((select jsonb_agg(jsonb_build_object('task', d.task_id, 'done_at', d.done_at, 'started_at', d.started_at,
              'ms', (d.stats->>'ms')::bigint, 'len', (d.stats->>'len')::integer, 'typed', (d.stats->>'typed')::integer,
              'runs', (d.stats->>'runs')::integer, 'tries', coalesce((d.stats->>'tries')::integer, 0),
              'in_lesson', public._in_lesson(p.class_label, d.done_at)) order by d.done_at)
            from public.task_done d where d.student_id = p.id and d.done_at >= f and d.done_at < t), '[]'::jsonb),
        'xp_earned', (select coalesce(sum(greatest(l.d_xp, 0)), 0) from public.ledger l where l.student_id = p.id and l.created_at >= f and l.created_at < t),
        'coins_spent', (select coalesce(sum(-l.d_coins), 0) from public.ledger l where l.student_id = p.id and l.source = 'shop' and l.d_coins < 0 and l.created_at >= f and l.created_at < t),
        'purchases', (select count(*) from public.ledger l where l.student_id = p.id and l.source = 'shop' and l.d_coins < 0 and l.created_at >= f and l.created_at < t),
        'shop_opens', (select count(*) from public.events e where e.student_id = p.id and e.type = 'shop_open' and e.at >= f and e.at < t),
        'item_taps', (select count(*) from public.events e where e.student_id = p.id and e.type in ('item_tap', 'item_want', 'buy_open') and e.at >= f and e.at < t),
        -- стимули від вчителя і чи повернувся учень протягом 48 год
        'stimuli', coalesce((select jsonb_agg(jsonb_build_object('at', x.at, 'kind', x.kind,
              'returned', exists (select 1 from public.activity a where a.student_id = p.id and a.at > x.at and a.at < x.at + interval '48 hours'))) from (
            select l.created_at at, case when l.source = 'gift' then 'gift' else 'award' end kind from public.ledger l
             where l.student_id = p.id and l.source in ('admin', 'gift') and (l.d_coins > 0 or l.d_xp > 0 or l.source = 'gift') and l.created_at >= f and l.created_at < t
            union all
            select sb.awarded_at, 'badge' from public.student_badges sb where sb.student_id = p.id and sb.badge_id not in ('first-login', 'first-print') and sb.awarded_at >= f and sb.awarded_at < t) x), '[]'::jsonb)
      ) order by p.class_label, p.real_name) from per p), '[]'::jsonb),
    'daily', coalesce((select jsonb_agg(jsonb_build_object('day', d, 'class', c, 'sec_in_lesson', coalesce(il, 0), 'sec_outside', coalesce(ou, 0),
              'students', ids, 'students_outside', ids_out) order by d, c) from (
        select lt::date d, class_label c, sum(secs) filter (where in_lesson) il, sum(secs) filter (where not in_lesson) ou,
               jsonb_agg(distinct student_id) ids, coalesce(jsonb_agg(distinct student_id) filter (where not in_lesson), '[]'::jsonb) ids_out
        from act group by 1, 2) x), '[]'::jsonb),
    'hours', coalesce((select jsonb_agg(jsonb_build_object('hour', h, 'dow', w, 'class', c, 'sec', s, 'in_lesson', il)) from (
        select extract(hour from lt)::int h, extract(isodow from lt)::int w, class_label c, in_lesson il, sum(secs) s from act group by 1, 2, 3, 4) x), '[]'::jsonb),
    'devices', coalesce((select jsonb_agg(jsonb_build_object('device', device, 'class', c, 'sec', s, 'students', n)) from (
        select a.device, a.class_label c, sum(a.secs) s, count(distinct a.student_id) n from act a group by 1, 2) x), '[]'::jsonb),
    'shop', coalesce((select jsonb_agg(jsonb_build_object('item', i.id, 'name', i.name, 'kind', i.kind, 'price', i.price, 'rarity', i.rarity, 'min_level', i.min_level,
        'seen', (select count(distinct e.student_id) from public.events e join st on st.id = e.student_id where e.type = 'item_seen' and e.ref = i.id and e.at >= f and e.at < t),
        'taps', (select count(*) from public.events e join st on st.id = e.student_id where e.type = 'item_tap' and e.ref = i.id and e.at >= f and e.at < t),
        'wants', (select count(*) from public.events e join st on st.id = e.student_id where e.type = 'item_want' and e.ref = i.id and e.at >= f and e.at < t),
        'want_students', (select count(distinct e.student_id) from public.events e join st on st.id = e.student_id where e.type in ('item_want', 'item_tap', 'buy_open') and e.ref = i.id and e.at >= f and e.at < t),
        'buy_opens', (select count(*) from public.events e join st on st.id = e.student_id where e.type = 'buy_open' and e.ref = i.id and e.at >= f and e.at < t),
        'bought', (select count(*) from public.student_items si join st on st.id = si.student_id where si.item_id = i.id and si.source = 'shop'),
        'worn', (select count(*) from st where st.avatar->>'costume' = i.id or st.avatar->>'bg' = i.id)
      ) order by i.sort, i.price) from public.items i where i.active), '[]'::jsonb)
  ));
end $$;

-- адмінка бачить стать
create or replace function public.admin_overview(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  return jsonb_build_object(
    'students', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', s.id, 'real_name', s.real_name, 'class_label', s.class_label, 'nickname', s.nickname, 'gender', s.gender,
        'code_tail', s.code_tail, 'xp', s.xp, 'coins', s.coins, 'level', public.level_of(s.xp),
        'blocked', s.blocked, 'hidden', s.hidden, 'test_account', s.test_account, 'last_seen', s.last_seen, 'created_at', s.created_at, 'avatar', s.avatar,
        'badges', (select coalesce(jsonb_agg(sb.badge_id), '[]'::jsonb) from public.student_badges sb where sb.student_id = s.id),
        'items', public._student_items(s.id)
      ) order by s.class_label, s.real_name) from public.students s), '[]'::jsonb),
    'badges', coalesce((select jsonb_agg(to_jsonb(b) order by b.created_at) from public.badges b), '[]'::jsonb),
    'items', coalesce((select jsonb_agg(to_jsonb(i) order by i.sort, i.price) from public.items i), '[]'::jsonb)
  );
end $$;

revoke all on function public._norm_class(text) from public, anon, authenticated;
revoke all on function public._in_lesson(text, timestamptz) from public, anon, authenticated;
revoke all on function public._dev(text) from public, anon, authenticated;
revoke all on function public.student_ping(text, text, text, integer, text) from public, anon, authenticated;
revoke all on function public.student_events(text, jsonb, text) from public, anon, authenticated;
revoke all on function public.admin_set_gender(text, uuid[], text) from public, anon, authenticated;
grant execute on function public.student_ping(text, text, text, integer, text) to anon, authenticated;
grant execute on function public.student_events(text, jsonb, text) to anon, authenticated;
grant execute on function public.admin_set_gender(text, uuid[], text) to anon, authenticated;
