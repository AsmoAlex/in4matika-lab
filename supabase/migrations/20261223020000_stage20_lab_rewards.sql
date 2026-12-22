-- Етап 20: нагороди «Лабораторії 1.0»: 250 XP, 75 Байтсів і бейдж «Санта стежить» за всі призи Лаб-клешні.
-- Поки урок lab1 закритий, нічого не нараховується.
insert into public.games (id, lesson, title, xp, coins, bonus3, sort) values
  ('lab-santa', 'lab1', 'Санта, пуск!', 50, 15, 0, 1),
  ('lab-bird', 'lab1', 'Код через дорогу', 45, 12, 0, 2),
  ('lab-catch', 'lab1', 'Лови тип!', 45, 13, 0, 3),
  ('lab-claw', 'lab1', 'Лаб-клешня', 0, 0, 0, 4);        -- тут лише зірки: нагорода йде по кульках

-- призи клешні: кожен зараховується учневі один раз
create table public.game_prizes (
  id text primary key,
  game_id text not null references public.games on delete cascade,
  xp integer not null default 0 check (xp between 0 and 200),
  coins integer not null default 0 check (coins between 0 and 200),
  sort integer not null default 0
);
create table public.student_prizes (
  student_id uuid not null references public.students on delete cascade,
  prize_id text not null references public.game_prizes on delete cascade,
  at timestamptz not null default now(),
  primary key (student_id, prize_id)
);
-- бейдж за всі призи гри
alter table public.games add column badge_id text references public.badges on delete set null;
alter table public.game_prizes enable row level security;
alter table public.student_prizes enable row level security;
revoke all on public.game_prizes, public.student_prizes from public, anon, authenticated;

insert into public.game_prizes (id, game_id, xp, coins, sort) values
  ('claw-1', 'lab-claw', 20, 0, 1), ('claw-2', 'lab-claw', 0, 10, 2), ('claw-3', 'lab-claw', 20, 0, 3),
  ('claw-4', 'lab-claw', 30, 0, 4), ('claw-5', 'lab-claw', 0, 10, 5), ('claw-6', 'lab-claw', 0, 15, 6),
  ('claw-7', 'lab-claw', 40, 0, 7), ('claw-8', 'lab-claw', 0, 0, 8);

update public.games set badge_id = (select id from public.badges where id = 'b-30409c21' and name = 'Санта стежить') where id = 'lab-claw';
do $$ begin if (select badge_id from public.games where id = 'lab-claw') is null then raise exception 'Бейдж «Санта стежить» не знайдено'; end if; end $$;

-- стан лабораторії; без токена повертає лише вигляд бейджа
create or replace function public.student_lab(p_token text default null) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students; b jsonb;
begin
  select jsonb_build_object('id', b0.id, 'name', b0.name, 'emoji', b0.emoji, 'color', b0.color, 'art', b0.art, 'design', b0.design) into b
    from public.games g join public.badges b0 on b0.id = g.badge_id where g.id = 'lab-claw';
  if p_token is null then return jsonb_build_object('badge', b); end if;
  s := public._student_from(p_token);
  return jsonb_build_object('badge', b, 'me', public._student_card(s.id, false) || jsonb_build_object('coins', s.coins),
    'lesson_open', public._lesson_open('lab1'),
    'stars', coalesce((select jsonb_object_agg(r.game_id, r.stars) from public.game_results r join public.games g on g.id = r.game_id where r.student_id = s.id and g.lesson = 'lab1'), '{}'::jsonb),
    'prizes', coalesce((select jsonb_agg(p.prize_id) from public.student_prizes p where p.student_id = s.id), '[]'::jsonb),
    'has_badge', exists (select 1 from public.student_badges sb join public.games g on g.badge_id = sb.badge_id where g.id = 'lab-claw' and sb.student_id = s.id));
end $$;

create or replace function public.student_prize(p_token text, p_prize text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students; p public.game_prizes; g public.games; lvl0 integer; fresh boolean; won boolean := false; bname text;
begin
  s := public._student_from(p_token);
  select * into p from public.game_prizes where id = p_prize;
  if not found then raise exception 'Такого призу немає.' using errcode = 'P0001', hint = 'game'; end if;
  select * into g from public.games where id = p.game_id;
  if not g.active then raise exception 'Такої гри немає.' using errcode = 'P0001', hint = 'game'; end if;
  if not public._lesson_open(g.lesson) then
    raise exception 'Цей урок поки що закритий вчителем.' using errcode = 'P0001', hint = 'closed';
  end if;
  perform 1 from public.students where id = s.id for update;   -- два запити поспіль не дадуть подвійної нагороди
  lvl0 := public.level_of(s.xp);
  insert into public.student_prizes (student_id, prize_id) values (s.id, p.id) on conflict do nothing;
  fresh := found;
  if fresh and (p.xp > 0 or p.coins > 0) then perform public._award(s.id, p.xp, p.coins, 'Приз: ' || g.title, 'game'); end if;
  -- усі призи зібрано → бейдж
  if g.badge_id is not null and not exists (select 1 from public.game_prizes q where q.game_id = g.id
       and not exists (select 1 from public.student_prizes x where x.student_id = s.id and x.prize_id = q.id)) then
    insert into public.student_badges (student_id, badge_id, reason) values (s.id, g.badge_id, 'Усі призи гри «' || g.title || '»') on conflict do nothing;
    if found then
      won := true; select name into bname from public.badges where id = g.badge_id;
      insert into public.ledger (student_id, reason, source) values (s.id, 'Бейдж «' || bname || '»: ' || g.title, 'badge');
    end if;
  end if;
  select * into s from public.students where id = s.id;
  return jsonb_build_object('fresh', fresh, 'xp', case when fresh then p.xp else 0 end, 'coins', case when fresh then p.coins else 0 end,
    'badge_won', won, 'level_before', lvl0, 'level_after', public.level_of(s.xp),
    'me', public._student_card(s.id, false) || jsonb_build_object('coins', s.coins));
end $$;

revoke all on function public.student_lab(text) from public, anon, authenticated;
revoke all on function public.student_prize(text, text) from public, anon, authenticated;
grant execute on function public.student_lab(text) to anon, authenticated;
grant execute on function public.student_prize(text, text) to anon, authenticated;
