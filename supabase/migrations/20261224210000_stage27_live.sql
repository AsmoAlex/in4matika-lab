-- Етап 27: «Наживо» в огляді аналітики — хто зараз на сайті, хто був останнім і що робив.
-- Нічого нового не збираємо: складаємо докупи активність, завдання, ігри, магазин, бейджі. Лише читання, лише для вчителя.
-- p_student — докладно про одного учня: більше дій і код, над яким він працює.
create or replace function public.admin_live(p_token text, p_class text default null, p_student uuid default null) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare lim integer := case when p_student is null then 6 else 40 end; f timestamptz := now() - interval '30 days';
begin
  perform public._admin_from(p_token);
  return (
  with la as (
    select s.id, s.real_name, s.class_label, s.nickname, a.at, a.page, a.kind, a.device
      from public.students s
      cross join lateral (select x.at, x.page, x.kind, x.device from public.activity x where x.student_id = s.id order by x.at desc limit 1) a
     where not s.test_account and (p_student is null or s.id = p_student) and (nullif(p_class, '') is null or s.class_label = p_class)
     order by a.at desc limit 40),
  st as (select la.*, la.at > now() - interval '75 seconds' as online, row_number() over (order by la.at desc) n from la)
  select jsonb_build_object('now', now(),
    'students', coalesce((select jsonb_agg(jsonb_build_object('id', st.id, 'name', st.real_name, 'class', st.class_label, 'nick', st.nickname, 'at', st.at, 'page', st.page, 'kind', st.kind, 'dev', st.device, 'online', st.online,
      'today', (select coalesce(sum(a.secs), 0) from public.activity a where a.student_id = st.id and a.at >= date_trunc('day', now() at time zone 'Europe/Kyiv') at time zone 'Europe/Kyiv'),
      'acts', coalesce((select jsonb_agg(jsonb_build_object('at', z.at, 't', z.t, 'x', z.x, 'n', z.n) order by z.at desc) from (
        select * from (
          (select v.at, 'page' t, v.page x, null::integer as n from (
              select a.at - make_interval(secs => a.secs) as at, a.page, lag(a.page) over w as pp, lag(a.at) over w as pa
                from (select * from public.activity q where q.student_id = st.id order by q.at desc limit 400) a window w as (order by a.at)) v
            where v.pp is distinct from v.page or v.at - v.pa > interval '10 minutes' order by v.at desc limit lim)
          union all
          (select d.done_at, 'done', t.title, d.xp from public.task_done d join public.tasks t on t.id = d.task_id where d.student_id = st.id and d.done_at > f order by 1 desc limit lim)
          union all
          (select d.updated_at, 'code', t.title, coalesce((d.stats->>'runs')::integer, 0) from public.task_drafts d join public.tasks t on t.id = d.task_id
            where d.student_id = st.id and d.updated_at > f and d.code <> '' and not exists (select 1 from public.task_done o where o.student_id = st.id and o.task_id = d.task_id) order by 1 desc limit lim)
          union all
          (select g.updated_at, 'win', t.title, g.stars::integer from public.game_results g join public.games t on t.id = g.game_id where g.student_id = st.id and g.updated_at > f order by 1 desc limit lim)
          union all
          (select i.last_at, 'play', t.title, i.fails from public.item_stats i join public.games t on t.id = i.item where i.student_id = st.id and i.last_at > f
              and not exists (select 1 from public.game_results g where g.student_id = st.id and g.game_id = i.item and abs(extract(epoch from g.updated_at - i.last_at)) < 60) order by 1 desc limit lim)
          union all
          (select b.awarded_at, 'badge', x.name, null from public.student_badges b join public.badges x on x.id = b.badge_id where b.student_id = st.id and b.awarded_at > f and b.reason is distinct from 'Куплено в магазині' order by 1 desc limit lim)
          union all
          (select l.created_at, 'buy', coalesce(substring(l.reason from '«(.*)»'), l.reason), -l.d_coins from public.ledger l where l.student_id = st.id and l.source = 'shop' and l.d_coins < 0 and l.created_at > f order by 1 desc limit lim)
          union all
          (select p.updated_at, 'stuck', p.title, p.fails from public.problem_reports p where p.student_id = st.id and p.updated_at > f and p.status <> 'done' order by 1 desc limit lim)
          union all
          (select max(e.at), e.type, coalesce(i.name, ''), count(*)::integer from public.events e left join public.items i on i.id = e.ref
            where e.student_id = st.id and e.at > f and e.type in ('shop_open', 'lb_view', 'item_tap', 'item_want', 'wear') group by e.type, i.name, date_trunc('hour', e.at) order by 1 desc limit lim)
        ) u order by u.at desc limit lim) z), '[]'::jsonb))
      || case when p_student is null then '{}'::jsonb else jsonb_build_object('code', (
        select jsonb_build_object('title', t.title, 'code', d.code, 'at', d.updated_at, 'done', exists (select 1 from public.task_done o where o.student_id = st.id and o.task_id = d.task_id))
          from public.task_drafts d join public.tasks t on t.id = d.task_id where d.student_id = st.id and d.code <> '' and d.updated_at > now() - interval '1 day' order by d.updated_at desc limit 1)) end
      order by st.at desc) from st where st.online or st.n <= 8), '[]'::jsonb)));
end $$;
revoke all on function public.admin_live(text, text, uuid) from public, anon, authenticated;
grant execute on function public.admin_live(text, text, uuid) to anon, authenticated;
