-- Етап 40: відповідь на проблему учня через чат: текст, підказка кодом і назва завдання.
-- Повідомлення лежить у відкритому чаті й чекає, доки учень зайде.
alter table public.chat_messages
  add column code text not null default '' check (length(code) <= 2000),
  add column problem_id uuid references public.problem_reports on delete set null,
  add column about text not null default '' check (length(about) <= 160),
  add column page text not null default '' check (length(page) <= 80);
create index chat_messages_problem on public.chat_messages (problem_id, id) where problem_id is not null;

create or replace function public.admin_chat_reply(p_token text, p_student uuid, p_body text default '', p_code text default '', p_problem uuid default null) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare b text := left(btrim(coalesce(p_body, '')), 500); k text := regexp_replace(coalesce(p_code, ''), '\s+$', ''); r public.problem_reports; sid uuid := p_student; cid uuid;
begin
  perform public._admin_from(p_token);
  if length(k) > 2000 then raise exception 'Підказка задовга: до 2000 символів.' using errcode = 'P0001'; end if;
  if p_problem is not null then
    select * into r from public.problem_reports where id = p_problem;
    if not found then raise exception 'Цей запис уже видалено.' using errcode = 'P0001'; end if;
    sid := r.student_id;
  end if;
  if b = '' and btrim(k, E' \t\r\n') = '' then raise exception 'Напишіть повідомлення або додайте код.' using errcode = 'P0001'; end if;
  if btrim(k, E' \t\r\n') = '' then k := ''; end if;
  if b = '' then b := 'Ось підказка з кодом:'; end if;
  if not exists (select 1 from public.students where id = sid) then raise exception 'Учня не знайдено.' using errcode = 'P0001'; end if;
  insert into public.chats (student_id) values (sid) on conflict (student_id) where closed_at is null do nothing;
  select id into cid from public.chats where student_id = sid and closed_at is null for update;
  insert into public.chat_messages (chat_id, from_teacher, body, code, problem_id, about, page)
    values (cid, true, b, k, r.id, left(coalesce(nullif(r.title, ''), r.item, ''), 160), coalesce(r.page, ''));
  if r.id is not null and r.status = 'new' and r.sent_at is not null then update public.problem_reports set status = 'read' where id = r.id; end if;
end $$;

create or replace function public.student_chat(p_token text, p_chat uuid default null, p_after bigint default 0, p_seen boolean default false) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare sid uuid := public._student_peek(p_token); c public.chats; a bigint;
begin
  if sid is null then return null; end if;
  select * into c from public.chats where student_id = sid and closed_at is null;
  if not found then return null; end if;
  a := case when p_chat = c.id then coalesce(p_after, 0) else 0 end;
  if p_seen and a > 0 then
    update public.chat_messages set seen_at = now() where chat_id = c.id and from_teacher and seen_at is null and id <= a;
  end if;
  return jsonb_build_object('chat', c.id,
    'unread', (select count(*) from public.chat_messages m where m.chat_id = c.id and m.from_teacher and m.seen_at is null),
    'messages', coalesce((select jsonb_agg(jsonb_build_object('id', m.id, 'me', not m.from_teacher, 'body', m.body, 'code', m.code, 'about', m.about, 'page', m.page, 'at', m.created_at) order by m.id)
                            from public.chat_messages m where m.chat_id = c.id and m.id > a), '[]'::jsonb));
end $$;

create or replace function public.admin_chat(p_token text, p_student uuid) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students;
begin
  perform public._admin_from(p_token);
  select * into s from public.students where id = p_student;
  if not found then raise exception 'Учня не знайдено.' using errcode = 'P0001'; end if;
  update public.chat_messages m set seen_at = now() from public.chats c
   where c.id = m.chat_id and c.student_id = s.id and not m.from_teacher and m.seen_at is null;
  return jsonb_build_object('id', s.id, 'student', s.real_name, 'class', s.class_label,
    'open', exists (select 1 from public.chats where student_id = s.id and closed_at is null),
    'online', exists (select 1 from public.activity a where a.student_id = s.id and a.at > now() - interval '75 seconds'),
    'messages', coalesce((select jsonb_agg(to_jsonb(x) order by x.id) from (
      select m.id, m.chat_id as chat, m.from_teacher as me, m.body, m.code, m.about, m.created_at as at, m.seen_at is not null as seen
        from public.chat_messages m join public.chats c on c.id = m.chat_id where c.student_id = s.id order by m.id desc limit 200) x), '[]'::jsonb));
end $$;

create or replace function public.admin_problems(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  return coalesce((select jsonb_agg(to_jsonb(x) order by x.at desc) from (
    select p.id, p.student_id, s.real_name as student, s.nickname, s.class_label as class, s.test_account as test, p.item, p.title, p.page, p.fails, p.errors, p.code, p.device,
           p.comment, p.status, p.sent_at, p.solved_at, p.created_at, coalesce(p.sent_at, p.updated_at) as at,
           (select jsonb_agg(jsonb_build_object('body', m.body, 'code', m.code, 'at', m.created_at, 'seen', m.seen_at is not null, 'closed', c.closed_at is not null) order by m.id)
              from public.chat_messages m join public.chats c on c.id = m.chat_id where m.problem_id = p.id) as replies
      from public.problem_reports p join public.students s on s.id = p.student_id
     order by (p.sent_at is not null and p.status <> 'done') desc, p.updated_at desc limit 400) x), '[]'::jsonb);
end $$;

revoke all on function public.admin_chat_reply(text, uuid, text, text, uuid) from public, anon, authenticated;
grant execute on function public.admin_chat_reply(text, uuid, text, text, uuid) to anon, authenticated;
