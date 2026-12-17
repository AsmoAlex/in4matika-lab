-- Етап 7: практичні завдання з автоперевіркою та нагородою.
-- Перевірку коду робить браузер учня (Skulpt); сервер нагороджує лише раз за завдання
-- і відсіює очевидну вставку коду за статистикою набору.

create table public.tasks (
  id text primary key,
  lesson text not null,
  title text not null,
  xp integer not null default 20 check (xp between 0 and 500),
  coins integer not null default 10 check (coins between 0 and 500),
  sort integer not null default 0,
  active boolean not null default true
);

create table public.task_done (
  student_id uuid not null references public.students on delete cascade,
  task_id text not null references public.tasks on delete cascade,
  done_at timestamptz not null default now(),
  stats jsonb not null default '{}'::jsonb,
  primary key (student_id, task_id)
);
create index task_done_task_idx on public.task_done (task_id, done_at desc);

alter table public.tasks enable row level security;
alter table public.task_done enable row level security;

insert into public.tasks (id, lesson, title, xp, coins, sort) values
  ('pr17-1',  'pr17', 'Про себе',                     20, 10, 1),
  ('pr17-2',  'pr17', 'Визначення понять',            20, 10, 2),
  ('pr17-3',  'pr17', 'Вірш одним print',             25, 15, 3),
  ('pr17-4a', 'pr17', 'Периметр трикутника',          20, 10, 4),
  ('pr17-4b', 'pr17', 'Периметр з дробами',           20, 10, 5),
  ('pr17-5',  'pr17', 'Вартість покупки',             30, 15, 6),
  ('pr17-6',  'pr17', 'sep та end',                   30, 15, 7),
  ('hw17-1',  'pr17', 'ДЗ: ключові слова',            25, 15, 8),
  ('hw17-2',  'pr17', 'ДЗ: name та age',              25, 15, 9);

-- що вже виконано в цьому уроці
create or replace function public.student_tasks(p_token text, p_lesson text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students;
begin
  s := public._student_from(p_token);
  return jsonb_build_object(
    'me', public._student_card(s.id, false) || jsonb_build_object('coins', s.coins),
    'tasks', coalesce((select jsonb_agg(jsonb_build_object('id', t.id, 'xp', t.xp, 'coins', t.coins,
                        'done', d.done_at is not null) order by t.sort)
                         from public.tasks t left join public.task_done d on d.task_id = t.id and d.student_id = s.id
                        where t.lesson = p_lesson and t.active), '[]'::jsonb));
end $$;

-- завдання виконано: нагорода один раз
create or replace function public.student_task_done(p_token text, p_task text, p_stats jsonb) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare
  s public.students; t public.tasks;
  len integer := coalesce((p_stats->>'len')::integer, 0);
  typed integer := coalesce((p_stats->>'typed')::integer, 0);
  pastes integer := coalesce((p_stats->>'pastes')::integer, 0);
  ms bigint := coalesce((p_stats->>'ms')::bigint, 0);
  lvl0 integer; first boolean;
begin
  s := public._student_from(p_token);
  select * into t from public.tasks where id = p_task and active;
  if not found then
    raise exception 'Такого завдання немає.' using errcode = 'P0001', hint = 'task';
  end if;
  if exists (select 1 from public.task_done where student_id = s.id and task_id = t.id) then
    return jsonb_build_object('awarded', false, 'already', true, 'me', public._student_card(s.id, false) || jsonb_build_object('coins', s.coins));
  end if;
  -- код має бути набраний: більша частина символів — з клавіатури, і не швидше за ~15 символів/с
  if pastes > 0 or len < 1 or typed < len * 0.6 or ms < len * 65 then
    raise exception 'Схоже, код не набраний вручну. Перепиши його сам — і нагорода твоя!' using errcode = 'P0001', hint = 'typed';
  end if;
  -- не частіше одного завдання на 5 секунд
  if exists (select 1 from public.task_done where student_id = s.id and done_at > now() - interval '5 seconds') then
    raise exception 'Не так швидко 🙂 Спробуй ще раз за мить.' using errcode = 'P0001', hint = 'rate';
  end if;
  lvl0 := public.level_of(s.xp);
  first := not exists (select 1 from public.task_done where student_id = s.id);
  insert into public.task_done (student_id, task_id, stats)
  values (s.id, t.id, jsonb_build_object('len', len, 'typed', typed, 'ms', ms, 'runs', coalesce((p_stats->>'runs')::integer, 0)));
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

-- вчителю: хто що виконав
create or replace function public.admin_task_log(p_token text, p_lesson text default null) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  return coalesce((select jsonb_agg(jsonb_build_object('student', st.real_name, 'class', st.class_label,
            'task', t.title, 'task_id', t.id, 'done_at', d.done_at, 'stats', d.stats) order by d.done_at desc)
     from public.task_done d join public.tasks t on t.id = d.task_id join public.students st on st.id = d.student_id
    where p_lesson is null or t.lesson = p_lesson), '[]'::jsonb);
end $$;

revoke all on function public.student_tasks(text, text) from public, anon, authenticated;
revoke all on function public.student_task_done(text, text, jsonb) from public, anon, authenticated;
revoke all on function public.admin_task_log(text, text) from public, anon, authenticated;
grant execute on function public.student_tasks(text, text) to anon, authenticated;
grant execute on function public.student_task_done(text, text, jsonb) to anon, authenticated;
grant execute on function public.admin_task_log(text, text) to anon, authenticated;
