-- in4 · Етап 37: однаковий XP — однакове місце (профіль, медалі ТОП-10). Наступний після трьох перших — четвертий.
create or replace function public._rank_of(p_id uuid) returns integer
language sql stable security definer set search_path = public
as $$
  select r::integer from (
    select id, rank() over (order by xp desc) as r
      from public.students where not blocked and not hidden and nickname is not null) t where t.id = p_id
$$;
