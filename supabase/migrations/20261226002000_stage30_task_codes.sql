-- Етап 30: код усіх учнів з одного завдання — лише для вчителя, лише читання.
create or replace function public.admin_task_codes(p_token text, p_task text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  return coalesce((
    select jsonb_agg(jsonb_build_object('student', s.real_name, 'class', s.class_label, 'code', d.code, 'at', d.updated_at,
             'done', exists (select 1 from public.task_done o where o.student_id = s.id and o.task_id = p_task)) order by s.class_label, s.real_name)
      from public.task_drafts d join public.students s on s.id = d.student_id
     where d.task_id = p_task and btrim(d.code) <> '' and not s.test_account), '[]'::jsonb);
end $$;
revoke all on function public.admin_task_codes(text, text) from public, anon, authenticated;
grant execute on function public.admin_task_codes(text, text) to anon, authenticated;
