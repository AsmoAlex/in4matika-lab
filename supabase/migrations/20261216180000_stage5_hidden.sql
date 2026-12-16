-- ============================================================
-- in4 lab · Етап 5: приховані учні (не показуються в рейтингу).
-- ============================================================
alter table public.students add column if not exists hidden boolean not null default false;

create or replace function public._rank_of(p_id uuid) returns integer
language sql stable security definer set search_path = public
as $$
  select r from (
    select id, row_number() over (order by xp desc, nickname) as r
      from public.students where not blocked and not hidden and nickname is not null) t where t.id = p_id
$$;

create or replace function public.leaderboard(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare me uuid;
begin
  begin
    me := (public._student_from(p_token)).id;
  exception when others then
    perform public._admin_from(p_token);
  end;
  return coalesce((
    select jsonb_agg(public._student_card(s.id, false) || jsonb_build_object('me', s.id = me)
                     order by s.xp desc, s.nickname)
      from public.students s
     where not s.blocked and not s.hidden and s.nickname is not null), '[]'::jsonb);
end $$;

create or replace function public.admin_overview(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  return jsonb_build_object(
    'students', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', s.id, 'real_name', s.real_name, 'class_label', s.class_label, 'nickname', s.nickname,
        'code_tail', s.code_tail, 'xp', s.xp, 'coins', s.coins, 'level', public.level_of(s.xp),
        'blocked', s.blocked, 'hidden', s.hidden, 'last_seen', s.last_seen, 'created_at', s.created_at, 'avatar', s.avatar,
        'badges', (select coalesce(jsonb_agg(sb.badge_id), '[]'::jsonb) from public.student_badges sb where sb.student_id = s.id),
        'items', public._student_items(s.id)
      ) order by s.class_label, s.real_name) from public.students s), '[]'::jsonb),
    'badges', coalesce((select jsonb_agg(to_jsonb(b) order by b.created_at) from public.badges b), '[]'::jsonb),
    'items', coalesce((select jsonb_agg(to_jsonb(i) order by i.sort, i.price) from public.items i), '[]'::jsonb)
  );
end $$;

create or replace function public.admin_set_hidden(p_token text, p_student uuid, p_hidden boolean) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  update public.students set hidden = coalesce(p_hidden, false) where id = p_student;
  if not found then raise exception 'Учня не знайдено.' using errcode = 'P0001'; end if;
end $$;

revoke all on function public.admin_set_hidden(text, uuid, boolean) from public, anon, authenticated;
grant execute on function public.admin_set_hidden(text, uuid, boolean) to anon, authenticated;
update public.app_meta set value = 'v5-hidden', updated_at = now() where key = 'schema';
