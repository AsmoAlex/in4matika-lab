-- Аналітика: денна й погодинна статистика з розбивкою на класи.

create or replace function public.admin_analytics(p_token text, p_from date, p_to date) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare f timestamptz; t timestamptz;
begin
  perform public._admin_from(p_token);
  f := (coalesce(p_from, date '2026-12-01'))::timestamp at time zone 'Europe/Kyiv';
  t := (coalesce(p_to, (now() at time zone 'Europe/Kyiv')::date) + 1)::timestamp at time zone 'Europe/Kyiv';
  return (
  with st as (select * from public.students where not test_account),
  act as (
    select a.*, st.class_label, (a.at at time zone 'Europe/Kyiv') as lt,
      exists (select 1 from public.lesson_slots l where l.class_label = st.class_label
               and l.dow = extract(isodow from a.at at time zone 'Europe/Kyiv')
               and (a.at at time zone 'Europe/Kyiv')::time between l.t_start and l.t_end) as in_lesson
    from public.activity a join st on st.id = a.student_id where a.at >= f and a.at < t),
  per as (
    select st.id, st.real_name, st.class_label, st.nickname, st.xp, st.coins, st.created_at, st.last_seen,
      (select count(*) from public.sessions se where se.student_id = st.id) > 0 or st.last_seen is not null as logged_in,
      coalesce(sum(a.secs), 0) as total,
      coalesce(sum(a.secs) filter (where a.in_lesson), 0) as in_lesson,
      coalesce(sum(a.secs) filter (where not a.in_lesson), 0) as outside,
      coalesce(sum(a.secs) filter (where a.kind = 'lesson'), 0) as k_lesson,
      coalesce(sum(a.secs) filter (where a.kind = 'practice'), 0) as k_practice,
      coalesce(sum(a.secs) filter (where a.kind = 'editor'), 0) as k_editor,
      coalesce(sum(a.secs) filter (where a.kind = 'cabinet'), 0) as k_cabinet,
      coalesce(sum(a.secs) filter (where a.kind in ('home', 'other')), 0) as k_other,
      coalesce(sum(a.secs) filter (where a.kind in ('lesson', 'practice', 'editor') and not a.in_lesson), 0) as study_outside,
      count(distinct a.lt::date) as days,
      count(distinct a.lt::date) filter (where not a.in_lesson) as days_outside
    from st left join act a on a.student_id = st.id
    group by st.id, st.real_name, st.class_label, st.nickname, st.xp, st.coins, st.created_at, st.last_seen)
  select jsonb_build_object(
    'from', (f at time zone 'Europe/Kyiv')::date, 'to', ((t at time zone 'Europe/Kyiv')::date - 1), 'generated_at', now(),
    'slots', coalesce((select jsonb_agg(jsonb_build_object('class', class_label, 'dow', dow, 'start', to_char(t_start, 'HH24:MI'), 'end', to_char(t_end, 'HH24:MI')) order by class_label, dow, t_start) from public.lesson_slots), '[]'::jsonb),
    'tasks_total', (select count(*) from public.tasks where active),
    'hw_total', (select count(*) from public.tasks where active and id like 'hw%'),
    'students', coalesce((select jsonb_agg(jsonb_build_object(
        'id', p.id, 'name', p.real_name, 'class', p.class_label, 'nickname', p.nickname, 'xp', p.xp, 'coins', p.coins,
        'registered', p.nickname is not null, 'logged_in', p.logged_in, 'last_seen', p.last_seen,
        'sec_total', p.total, 'sec_in_lesson', p.in_lesson, 'sec_outside', p.outside,
        'sec_lesson_pages', p.k_lesson, 'sec_practice', p.k_practice, 'sec_editor', p.k_editor, 'sec_cabinet', p.k_cabinet, 'sec_other', p.k_other,
        'sec_study_outside', p.study_outside, 'days_active', p.days, 'days_active_outside', p.days_outside,
        'tasks_done', (select count(*) from public.task_done d where d.student_id = p.id and d.done_at >= f and d.done_at < t),
        'hw_done', (select count(*) from public.task_done d where d.student_id = p.id and d.task_id like 'hw%' and d.done_at >= f and d.done_at < t),
        'tasks_done_outside', (select count(*) from public.task_done d where d.student_id = p.id and d.done_at >= f and d.done_at < t
            and not exists (select 1 from public.lesson_slots l where l.class_label = p.class_label
               and l.dow = extract(isodow from d.done_at at time zone 'Europe/Kyiv')
               and (d.done_at at time zone 'Europe/Kyiv')::time between l.t_start and l.t_end)),
        'xp_earned', (select coalesce(sum(greatest(l.d_xp, 0)), 0) from public.ledger l where l.student_id = p.id and l.created_at >= f and l.created_at < t),
        'coins_spent', (select coalesce(sum(-l.d_coins), 0) from public.ledger l where l.student_id = p.id and l.source = 'shop' and l.d_coins < 0 and l.created_at >= f and l.created_at < t),
        'purchases', (select count(*) from public.ledger l where l.student_id = p.id and l.source = 'shop' and l.d_coins < 0 and l.created_at >= f and l.created_at < t)
      ) order by p.class_label, p.real_name) from per p), '[]'::jsonb),
    -- по днях і годинах — з розбивкою на класи (фільтр класу в адмінці)
    'daily', coalesce((select jsonb_agg(jsonb_build_object('day', d, 'class', c, 'sec_in_lesson', coalesce(il, 0), 'sec_outside', coalesce(ou, 0),
              'students', ids, 'students_outside', ids_out) order by d, c) from (
        select lt::date d, class_label c, sum(secs) filter (where in_lesson) il, sum(secs) filter (where not in_lesson) ou,
               jsonb_agg(distinct student_id) ids, coalesce(jsonb_agg(distinct student_id) filter (where not in_lesson), '[]'::jsonb) ids_out
        from act group by 1, 2) x), '[]'::jsonb),
    'hours', coalesce((select jsonb_agg(jsonb_build_object('hour', h, 'dow', w, 'class', c, 'sec', s, 'in_lesson', il)) from (
        select extract(hour from lt)::int h, extract(isodow from lt)::int w, class_label c, in_lesson il, sum(secs) s from act group by 1, 2, 3, 4) x), '[]'::jsonb)
  ));
end $$;

