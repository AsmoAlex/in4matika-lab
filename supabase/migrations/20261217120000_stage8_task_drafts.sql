-- Етап 8: чернетки завдань на сервері — прогрес не губиться при тривозі чи відключенні світла,
-- і завдання можна продовжити з іншого пристрою.

create table public.task_drafts (
  student_id uuid not null references public.students on delete cascade,
  task_id text not null references public.tasks on delete cascade,
  code text not null default '' check (length(code) <= 20000),
  stats jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  primary key (student_id, task_id)
);
alter table public.task_drafts enable row level security;

create or replace function public.student_task_save(p_token text, p_task text, p_code text, p_stats jsonb) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students;
begin
  s := public._student_from(p_token);
  if not exists (select 1 from public.tasks where id = p_task) then
    raise exception 'Такого завдання немає.' using errcode = 'P0001', hint = 'task';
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

-- student_tasks тепер повертає й чернетки
create or replace function public.student_tasks(p_token text, p_lesson text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students;
begin
  s := public._student_from(p_token);
  return jsonb_build_object(
    'me', public._student_card(s.id, false) || jsonb_build_object('coins', s.coins),
    'tasks', coalesce((select jsonb_agg(jsonb_build_object('id', t.id, 'xp', t.xp, 'coins', t.coins,
                        'done', d.done_at is not null, 'code', dr.code, 'stats', dr.stats, 'saved_at', dr.updated_at) order by t.sort)
                         from public.tasks t
                         left join public.task_done d on d.task_id = t.id and d.student_id = s.id
                         left join public.task_drafts dr on dr.task_id = t.id and dr.student_id = s.id
                        where t.lesson = p_lesson and t.active), '[]'::jsonb));
end $$;

revoke all on function public.student_task_save(text, text, text, jsonb) from public, anon, authenticated;
grant execute on function public.student_task_save(text, text, text, jsonb) to anon, authenticated;
