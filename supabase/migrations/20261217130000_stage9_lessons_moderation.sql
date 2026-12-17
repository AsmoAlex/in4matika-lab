-- Етап 9: модерація уроків і завдань в адмінці + детальний журнал виконання.

create table public.lessons (
  id text primary key,
  title text not null,
  kind text not null default 'lesson' check (kind in ('lesson', 'practice')),
  url text not null default '',
  open boolean not null default true,
  sort integer not null default 0
);
alter table public.lessons enable row level security;
insert into public.lessons (id, title, kind, url, sort) values
  ('urok1', 'Урок 1 · Привіт, Python!', 'lesson', 'urok-01.html', 1),
  ('pr17', 'Практична №17 · Перші програми', 'practice', 'praktychna-17.html', 2);

-- скільки нараховано за виконання (щоб можна було точно скасувати)
alter table public.task_done add column xp integer not null default 0, add column coins integer not null default 0;
update public.task_done d set xp = t.xp, coins = t.coins from public.tasks t where t.id = d.task_id;

-- стан уроків — публічно, без входу (для головної та сторінок уроків)
create or replace function public.lessons_state() returns jsonb
language sql stable security definer set search_path = public, extensions
as $$ select coalesce(jsonb_agg(jsonb_build_object('id', id, 'open', open) order by sort), '[]'::jsonb) from public.lessons $$;

create or replace function public._lesson_open(p_lesson text) returns boolean
language sql stable security definer set search_path = public, extensions
as $$ select coalesce((select open from public.lessons where id = p_lesson), true) $$;

create or replace function public.student_tasks(p_token text, p_lesson text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students;
begin
  s := public._student_from(p_token);
  return jsonb_build_object(
    'me', public._student_card(s.id, false) || jsonb_build_object('coins', s.coins),
    'lesson_open', public._lesson_open(p_lesson),
    'tasks', coalesce((select jsonb_agg(jsonb_build_object('id', t.id, 'xp', t.xp, 'coins', t.coins, 'active', t.active,
                        'done', d.done_at is not null, 'code', dr.code, 'stats', dr.stats, 'saved_at', dr.updated_at) order by t.sort)
                         from public.tasks t
                         left join public.task_done d on d.task_id = t.id and d.student_id = s.id
                         left join public.task_drafts dr on dr.task_id = t.id and dr.student_id = s.id
                        where t.lesson = p_lesson), '[]'::jsonb));
end $$;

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
  insert into public.task_done (student_id, task_id, stats, xp, coins)
  values (s.id, t.id, jsonb_build_object('len', len, 'typed', typed, 'ms', ms,
            'runs', coalesce((p_stats->>'runs')::integer, 0), 'tries', coalesce((p_stats->>'tries')::integer, 0)), t.xp, t.coins);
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

create or replace function public.student_task_save(p_token text, p_task text, p_code text, p_stats jsonb) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students; t public.tasks;
begin
  s := public._student_from(p_token);
  select * into t from public.tasks where id = p_task;
  if not found then
    raise exception 'Такого завдання немає.' using errcode = 'P0001', hint = 'task';
  end if;
  if not public._lesson_open(t.lesson) then
    raise exception 'Цей урок поки що закритий вчителем.' using errcode = 'P0001', hint = 'closed';
  end if;
  if length(coalesce(p_code, '')) > 20000 then
    raise exception 'Код задовгий.' using errcode = 'P0001', hint = 'size';
  end if;
  insert into public.task_drafts (student_id, task_id, code, stats, updated_at)
  values (s.id, p_task, coalesce(p_code, ''), jsonb_build_object(
            'typed', greatest(0, coalesce((p_stats->>'typed')::integer, 0)),
            'pastes', greatest(0, coalesce((p_stats->>'pastes')::integer, 0)),
            'tries', greatest(0, coalesce((p_stats->>'tries')::integer, 0)),
            'ms', greatest(0, coalesce((p_stats->>'ms')::bigint, 0)),
            'runs', greatest(0, coalesce((p_stats->>'runs')::integer, 0))), now())
  on conflict (student_id, task_id) do update set code = excluded.code, stats = excluded.stats, updated_at = now();
  return jsonb_build_object('saved', true, 'at', now());
end $$;

-- ---------- адмінка ----------
create or replace function public.admin_lessons(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  return coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'title', l.title, 'kind', l.kind, 'url', l.url, 'open', l.open,
      'tasks', coalesce((select jsonb_agg(jsonb_build_object('id', t.id, 'title', t.title, 'xp', t.xp, 'coins', t.coins, 'active', t.active,
                  'done', (select count(*) from public.task_done d where d.task_id = t.id)) order by t.sort)
                 from public.tasks t where t.lesson = l.id), '[]'::jsonb)) order by l.sort)
    from public.lessons l), '[]'::jsonb);
end $$;

create or replace function public.admin_set_lesson(p_token text, p_lesson text, p_open boolean) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  update public.lessons set open = coalesce(p_open, open) where id = p_lesson;
  if not found then raise exception 'Урок не знайдено.' using errcode = 'P0001'; end if;
end $$;

create or replace function public.admin_save_task(p_token text, p_task text, p_title text, p_xp integer, p_coins integer, p_active boolean) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  if length(btrim(coalesce(p_title, ''))) < 2 then raise exception 'Назва завдання закоротка.' using errcode = 'P0001'; end if;
  if p_xp not between 0 and 500 or p_coins not between 0 and 500 then
    raise exception 'XP і Байтси — від 0 до 500.' using errcode = 'P0001';
  end if;
  update public.tasks set title = btrim(p_title), xp = p_xp, coins = p_coins, active = coalesce(p_active, active) where id = p_task;
  if not found then raise exception 'Завдання не знайдено.' using errcode = 'P0001'; end if;
end $$;

create or replace function public.admin_task_log(p_token text, p_lesson text default null) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  return coalesce((select jsonb_agg(jsonb_build_object('student_id', st.id, 'student', st.real_name, 'nickname', st.nickname,
            'class', st.class_label, 'task', t.title, 'task_id', t.id, 'lesson', t.lesson, 'done_at', d.done_at,
            'xp', d.xp, 'coins', d.coins, 'stats', d.stats) order by d.done_at desc)
     from public.task_done d join public.tasks t on t.id = d.task_id join public.students st on st.id = d.student_id
    where p_lesson is null or t.lesson = p_lesson), '[]'::jsonb);
end $$;

-- скасувати зарахування (наприклад, якщо код списано): нагорода повертається
create or replace function public.admin_task_revoke(p_token text, p_student uuid, p_task text) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare d public.task_done; t public.tasks;
begin
  perform public._admin_from(p_token);
  delete from public.task_done where student_id = p_student and task_id = p_task returning * into d;
  if not found then raise exception 'Це завдання не зараховане.' using errcode = 'P0001'; end if;
  select * into t from public.tasks where id = p_task;
  perform public._award(p_student, -d.xp, -d.coins, 'Скасовано: ' || coalesce(t.title, p_task), 'admin');
end $$;

revoke all on function public.lessons_state() from public, anon, authenticated;
revoke all on function public._lesson_open(text) from public, anon, authenticated;
revoke all on function public.admin_lessons(text) from public, anon, authenticated;
revoke all on function public.admin_set_lesson(text, text, boolean) from public, anon, authenticated;
revoke all on function public.admin_save_task(text, text, text, integer, integer, boolean) from public, anon, authenticated;
revoke all on function public.admin_task_revoke(text, uuid, text) from public, anon, authenticated;
grant execute on function public.lessons_state() to anon, authenticated;
grant execute on function public.admin_lessons(text) to anon, authenticated;
grant execute on function public.admin_set_lesson(text, text, boolean) to anon, authenticated;
grant execute on function public.admin_save_task(text, text, text, integer, integer, boolean) to anon, authenticated;
grant execute on function public.admin_task_revoke(text, uuid, text) to anon, authenticated;
