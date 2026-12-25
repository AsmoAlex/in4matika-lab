-- Етап 31: чат вчителя з учнем. Починає лише вчитель; учень відповідає, поки чат відкритий; закриває вчитель.
create table public.chats (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students on delete cascade,
  opened_at timestamptz not null default now(),
  closed_at timestamptz
);
create unique index chats_one_open on public.chats (student_id) where closed_at is null;
create index chats_student on public.chats (student_id, opened_at desc);
create table public.chat_messages (
  id bigserial primary key,
  chat_id uuid not null references public.chats on delete cascade,
  from_teacher boolean not null,
  body text not null check (length(body) between 1 and 500),
  created_at timestamptz not null default now(),
  seen_at timestamptz
);
create index chat_messages_chat on public.chat_messages (chat_id, id);
alter table public.chats enable row level security;
alter table public.chat_messages enable row level security;
revoke all on public.chats, public.chat_messages from anon, authenticated;

-- учень за токеном без оновлення «останній візит»: фонова перевірка чату не має псувати аналітику
create or replace function public._student_peek(p_token text) returns uuid
language sql stable security definer set search_path = public, extensions
as $$
  select st.id from public.sessions se join public.students st on st.id = se.student_id
   where se.token_hash = public._hash(p_token) and se.expires_at > now() and not st.blocked
$$;

-- відкритий чат учня: нові повідомлення після p_after; p_seen — вікно чату відкрите, усе до p_after прочитано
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
    'messages', coalesce((select jsonb_agg(jsonb_build_object('id', m.id, 'me', not m.from_teacher, 'body', m.body, 'at', m.created_at) order by m.id)
                            from public.chat_messages m where m.chat_id = c.id and m.id > a), '[]'::jsonb));
end $$;

create or replace function public.student_chat_send(p_token text, p_chat uuid, p_body text) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students; b text := left(btrim(coalesce(p_body, '')), 500); c public.chats;
begin
  s := public._student_from(p_token);
  select * into c from public.chats where id = p_chat and student_id = s.id and closed_at is null for update;
  if not found then raise exception 'Розмову вже завершено.' using errcode = 'P0001', hint = 'closed'; end if;
  if b = '' then raise exception 'Напиши повідомлення.' using errcode = 'P0001'; end if;
  if (select count(*) from public.chat_messages m where m.chat_id = c.id and not m.from_teacher and m.created_at > now() - interval '1 minute') >= 10 then
    raise exception 'Забагато повідомлень. Зачекай хвилину.' using errcode = 'P0001', hint = 'slow';
  end if;
  insert into public.chat_messages (chat_id, from_teacher, body) values (c.id, false, b);
end $$;

-- переписка з учнем для вчителя (разом із завершеними розмовами); відкривши її, вчитель прочитав відповіді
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
      select m.id, m.chat_id as chat, m.from_teacher as me, m.body, m.created_at as at, m.seen_at is not null as seen
        from public.chat_messages m join public.chats c on c.id = m.chat_id where c.student_id = s.id order by m.id desc limit 200) x), '[]'::jsonb));
end $$;

create or replace function public.admin_chat_send(p_token text, p_student uuid, p_body text) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare b text := left(btrim(coalesce(p_body, '')), 500); cid uuid;
begin
  perform public._admin_from(p_token);
  if b = '' then raise exception 'Напишіть повідомлення.' using errcode = 'P0001'; end if;
  if not exists (select 1 from public.students where id = p_student) then raise exception 'Учня не знайдено.' using errcode = 'P0001'; end if;
  insert into public.chats (student_id) values (p_student) on conflict (student_id) where closed_at is null do nothing;
  select id into cid from public.chats where student_id = p_student and closed_at is null for update;
  insert into public.chat_messages (chat_id, from_teacher, body) values (cid, true, b);
end $$;

create or replace function public.admin_chat_close(p_token text, p_student uuid) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  update public.chats set closed_at = now() where student_id = p_student and closed_at is null;
end $$;

-- відкриті чати: для кнопки й сповіщень в адмінці
create or replace function public.admin_chats(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  return coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'student', s.real_name, 'class', s.class_label, 'last', l.body, 'last_me', l.from_teacher, 'last_id', l.id, 'at', l.created_at,
      'unread', (select count(*) from public.chat_messages m where m.chat_id = c.id and not m.from_teacher and m.seen_at is null)) order by l.id desc)
    from public.chats c join public.students s on s.id = c.student_id
    join lateral (select * from public.chat_messages m where m.chat_id = c.id order by m.id desc limit 1) l on true
   where c.closed_at is null), '[]'::jsonb);
end $$;

do $$
declare fn text;
begin
  revoke all on function public._student_peek(text) from public, anon, authenticated;
  foreach fn in array array['student_chat(text, uuid, bigint, boolean)', 'student_chat_send(text, uuid, text)', 'admin_chat(text, uuid)', 'admin_chat_send(text, uuid, text)', 'admin_chat_close(text, uuid)', 'admin_chats(text)'] loop
    execute 'revoke all on function public.' || fn || ' from public, anon, authenticated';
    execute 'grant execute on function public.' || fn || ' to anon, authenticated';
  end loop;
end $$;
