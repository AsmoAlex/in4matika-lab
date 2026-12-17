-- Етап 12: нові уроки (закриті), ігри в уроках з нагородою, Практична №18.

insert into public.lessons (id, title, kind, url, open, sort) values
  ('urok3', 'Урок 3 · Введення даних і арифметика', 'lesson', 'urok-03.html', false, 3),
  ('urok4', 'Урок 4 · Модулі math і random', 'lesson', 'urok-04.html', false, 4),
  ('pr18', 'Практична №18 · Команди і змінні', 'practice', 'praktychna-18.html', false, 5)
on conflict (id) do nothing;
update public.lessons set sort = 2 where id = 'pr17';

-- ігри в уроках: нагорода за перше проходження + бонус за 3 зірки
create table public.games (
  id text primary key,
  lesson text not null,
  title text not null,
  xp integer not null default 15 check (xp between 0 and 200),
  coins integer not null default 5 check (coins between 0 and 200),
  bonus3 integer not null default 5 check (bonus3 between 0 and 200),
  active boolean not null default true,
  sort integer not null default 0
);
create table public.game_results (
  student_id uuid not null references public.students on delete cascade,
  game_id text not null references public.games on delete cascade,
  stars smallint not null default 1 check (stars between 1 and 3),
  best_score integer not null default 0,
  plays integer not null default 1,
  first_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  bonus_paid boolean not null default false,
  primary key (student_id, game_id)
);
alter table public.games enable row level security;
alter table public.game_results enable row level security;

insert into public.games (id, lesson, title, xp, coins, bonus3, sort) values
  ('g3-boxes', 'urok3', 'Коробки-змінні', 15, 5, 5, 1),
  ('g3-input', 'urok3', 'Розмова з програмою', 10, 5, 5, 2),
  ('g3-pizza', 'urok3', 'Піцерія // і %', 15, 5, 5, 3),
  ('g3-order', 'urok3', 'Порядок дій', 10, 5, 5, 4),
  ('g3-quiz', 'urok3', 'Підсумковий квіз', 10, 5, 5, 5),
  ('g4-math', 'urok4', 'Майстерня math', 10, 5, 5, 1),
  ('g4-planet', 'urok4', 'Генератор планет', 15, 5, 5, 2),
  ('g4-dice', 'urok4', 'Чесний кубик', 10, 5, 5, 3),
  ('g4-quiz', 'urok4', 'Підсумковий квіз', 10, 5, 5, 4);

insert into public.tasks (id, lesson, title, xp, coins, sort) values
  ('pr18-1', 'pr18', 'Числові вирази', 20, 10, 1),
  ('pr18-2', 'pr18', 'Вираз з x', 25, 10, 2),
  ('pr18-3', 'pr18', 'Сума цифр', 25, 15, 3),
  ('pr18-4', 'pr18', 'Комп’ютерні мишки', 25, 15, 4),
  ('pr18-5', 'pr18', 'Площа круга', 20, 10, 5),
  ('pr18-6', 'pr18', 'Хлопці й дівчата', 30, 15, 6),
  ('pr18-7', 'pr18', 'Модуль rectangle', 30, 15, 7),
  ('hw18-1', 'pr18', 'ДЗ: сума покупки', 25, 15, 8),
  ('hw18-2', 'pr18', 'ДЗ: подарунок братикові', 30, 15, 9);

create or replace function public.student_game(p_token text, p_game text, p_stars integer, p_score integer) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students; g public.games; r public.game_results; st integer := least(greatest(coalesce(p_stars, 1), 1), 3);
  dx integer := 0; dc integer := 0; lvl0 integer;
begin
  s := public._student_from(p_token);
  select * into g from public.games where id = p_game;
  if not found or not g.active then raise exception 'Такої гри немає.' using errcode = 'P0001', hint = 'game'; end if;
  if not public._lesson_open(g.lesson) then
    raise exception 'Цей урок поки що закритий вчителем.' using errcode = 'P0001', hint = 'closed';
  end if;
  select * into r from public.game_results where student_id = s.id and game_id = g.id;
  if found and r.updated_at > now() - interval '3 seconds' then
    raise exception 'Не так швидко 🙂' using errcode = 'P0001', hint = 'rate';
  end if;
  lvl0 := public.level_of(s.xp);
  if not found then
    insert into public.game_results (student_id, game_id, stars, best_score) values (s.id, g.id, st, coalesce(p_score, 0));
    dx := g.xp; dc := g.coins;
    if st = 3 and g.bonus3 > 0 then dc := dc + g.bonus3; update public.game_results set bonus_paid = true where student_id = s.id and game_id = g.id; end if;
  else
    if st = 3 and not r.bonus_paid and g.bonus3 > 0 then dc := g.bonus3; end if;
    update public.game_results set stars = greatest(stars, st), best_score = greatest(best_score, coalesce(p_score, 0)),
      plays = plays + 1, updated_at = now(), bonus_paid = bonus_paid or (st = 3 and g.bonus3 > 0)
     where student_id = s.id and game_id = g.id;
  end if;
  if dx > 0 or dc > 0 then perform public._award(s.id, dx, dc, 'Гра: ' || g.title, 'game'); end if;
  select * into s from public.students where id = s.id;
  return jsonb_build_object('xp', dx, 'coins', dc, 'level_before', lvl0, 'level_after', public.level_of(s.xp),
    'me', public._student_card(s.id, false) || jsonb_build_object('coins', s.coins));
end $$;

create or replace function public.student_games(p_token text, p_lesson text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students;
begin
  s := public._student_from(p_token);
  return jsonb_build_object('me', public._student_card(s.id, false) || jsonb_build_object('coins', s.coins),
    'lesson_open', public._lesson_open(p_lesson),
    'games', coalesce((select jsonb_agg(jsonb_build_object('id', g.id, 'xp', g.xp, 'coins', g.coins, 'bonus3', g.bonus3,
        'stars', r.stars, 'best', r.best_score) order by g.sort)
      from public.games g left join public.game_results r on r.game_id = g.id and r.student_id = s.id where g.lesson = p_lesson and g.active), '[]'::jsonb));
end $$;

revoke all on function public.student_game(text, text, integer, integer) from public, anon, authenticated;
revoke all on function public.student_games(text, text) from public, anon, authenticated;
grant execute on function public.student_game(text, text, integer, integer) to anon, authenticated;
grant execute on function public.student_games(text, text) to anon, authenticated;
