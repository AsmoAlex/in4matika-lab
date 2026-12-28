-- Етап 33: 4 рівень відкриває все, що є на платформі зараз; оновлений урок 4.
-- Нове, що з'явиться пізніше, вчитель може запускати й з вищим рівнем.

-- кольори й базові емоції (дзеркало app/assets/robot.js)
create or replace function public._color_level(c text) returns integer
language sql immutable as $$
  select case c
    when 'blue' then 1 when 'orange' then 1 when 'lime' then 1 when 'white' then 1 when 'black' then 1
    when 'red' then 2 when 'pink' then 3 when 'teal' then 4 when 'yellow' then 4
    when 'sky' then 4 when 'violet' then 4 when 'mint' then 4 else null end
$$;
create or replace function public._emotion_level(e text) returns integer
language sql stable security definer set search_path = public as $$
  select coalesce(case e
    when 'normal' then 1 when 'happy' then 1 when 'love' then 1 when 'wow' then 1 when 'sleepy' then 1
    when 'angry' then 3 when 'dizzy' then 4 when 'rich' then 4 when 'confused' then 4
    when 'wink' then 4 when 'cry' then 4 when 'cool' then 4 else null end,
    (select d.min_level from public.emotion_drops d where d.id = e and d.active))
$$;
update public.emotion_drops set min_level = 4 where min_level > 4;
update public.items set min_level = 4 where min_level > 4;

-- вікно «Розблоковано весь контент!» кожен учень бачить один раз, на будь-якому пристрої
alter table public.students add column if not exists level4_seen_at timestamptz;

create or replace function public.student_brief(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students; l integer;
begin
  s := public._student_from(p_token); l := public.level_of(s.xp);
  return jsonb_build_object('id', s.id, 'nickname', s.nickname, 'xp', s.xp, 'coins', s.coins, 'level', l,
    'level_from', public.level_floor(l), 'level_to', public.level_floor(l + 1), 'avatar', s.avatar,
    'level4', l >= 4 and s.level4_seen_at is null,
    'gifts', (select count(*) from public.student_badges sb where sb.student_id = s.id and sb.gift and sb.gift_seen_at is null));
end $$;

create or replace function public.student_level4_seen(p_token text) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students;
begin
  s := public._student_from(p_token);
  update public.students set level4_seen_at = now() where id = s.id and level4_seen_at is null and public.level_of(xp) >= 4;
end $$;
revoke all on function public.student_level4_seen(text) from public, anon, authenticated;
grant execute on function public.student_level4_seen(text) to anon, authenticated;

-- урок 4: «Піцерію» замінює тест «Що виведе програма?», підсумковий квіз дає 25 XP і 10 Байтсів
insert into public.games (id, lesson, title, xp, coins, bonus3, sort) values ('g3-calc', 'urok3', 'Що виведе програма?', 15, 5, 5, 3);
update public.games set active = false where id = 'g3-pizza';
update public.games set xp = 25, coins = 10 where id = 'g3-quiz';
