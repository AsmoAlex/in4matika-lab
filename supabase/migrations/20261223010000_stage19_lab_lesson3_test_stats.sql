-- Етап 19: «Лабораторія 1.0» — урок 3, решта уроків зсувається; тестові акаунти не входять у зведення адмінки.
update public.lessons l set title = v.title, sort = v.sort
  from (values ('lab1', 'Урок 3 · Лабораторія 1.0', 3), ('urok3', 'Урок 4 · Введення даних і арифметика', 4),
               ('urok4', 'Урок 5 · Модулі math і random', 5), ('pr18', 'Практична №18 · Команди і змінні', 6)) v(id, title, sort)
 where l.id = v.id;

-- лічильник виконань: без тестових
create or replace function public.admin_lessons(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  return coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'title', l.title, 'kind', l.kind, 'url', l.url, 'open', l.open,
      'tasks', coalesce((select jsonb_agg(jsonb_build_object('id', t.id, 'title', t.title, 'xp', t.xp, 'coins', t.coins, 'active', t.active,
                  'done', (select count(*) from public.task_done d join public.students st on st.id = d.student_id
                            where d.task_id = t.id and not st.test_account)) order by t.sort)
                 from public.tasks t where t.lesson = l.id), '[]'::jsonb)) order by l.sort)
    from public.lessons l), '[]'::jsonb);
end $$;

-- загальний журнал: без тестових; історія в картці конкретного учня лишається повною
create or replace function public.admin_ledger(p_token text, p_student uuid default null) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  return coalesce((
    select jsonb_agg(r order by r.created_at desc) from (
      select l.id, l.student_id, s.real_name, s.nickname, l.d_xp, l.d_coins, l.reason, l.source, l.created_at
        from public.ledger l join public.students s on s.id = l.student_id
       where case when p_student is null then not s.test_account else l.student_id = p_student end
       order by l.created_at desc limit 300) r), '[]'::jsonb);
end $$;
