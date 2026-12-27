-- Етап 32: нагорода за боса. Перемога дає від 100 до 150 Байтсів і від 200 до 300 XP за серця й влучність.
-- Кращий результат у повторному бою доплачує лише різницю, тож за всі перемоги разом — не більше максимуму.
-- Бейдж «Жарений краб» — за першу перемогу. Поки урок закритий, нічого не нараховується.
insert into public.games (id, lesson, title, xp, coins, bonus3, sort) values ('boss-crab', 'boss1', 'Бос №1: Краб-404', 0, 0, 0, 1);   -- для аналітики; нагорода йде через student_boss_win

-- якщо вчитель уже створив такий бейдж у конструкторі, беремо його
insert into public.badges (id, name, emoji, description, color, art)
select 'boss-crab', 'Жарений краб', '🦀', 'Перемога над Крабом-404, стражем першого модуля', 'red', 'boss-crab'
 where not exists (select 1 from public.badges where name = 'Жарений краб');
update public.games set badge_id = (select id from public.badges where name = 'Жарений краб' order by created_at limit 1) where id = 'boss-crab';

create table public.bosses (
  id text primary key references public.games on delete cascade,
  hits integer not null check (hits > 0),        -- скільки влучань треба для перемоги
  hearts integer not null check (hearts > 0),
  xp_min integer not null, xp_max integer not null check (xp_max between xp_min and 1000),
  coins_min integer not null, coins_max integer not null check (coins_max between coins_min and 1000)
);
insert into public.bosses values ('boss-crab', 20, 5, 200, 300, 100, 150);

-- кожна перемога; run створює браузер на початку бою, тож повторно надісланий запит не рахується вдруге
create table public.boss_wins (
  run uuid primary key,
  student_id uuid not null references public.students on delete cascade,
  boss_id text not null references public.bosses on delete cascade,
  hearts integer not null, hits integer not null, tries integer not null, conts integer not null, secs integer not null,
  xp integer not null, coins integer not null,       -- результат цього бою
  d_xp integer not null, d_coins integer not null,   -- скільки за нього нараховано
  first boolean not null,
  at timestamptz not null default now()
);
create index boss_wins_student_idx on public.boss_wins (student_id, boss_id);
alter table public.bosses enable row level security;
alter table public.boss_wins enable row level security;
revoke all on public.bosses, public.boss_wins from public, anon, authenticated;

create or replace function public._boss_best(p_student uuid, p_boss text) returns jsonb
language sql stable security definer set search_path = public, extensions
as $$ select case when count(*) > 0 then jsonb_build_object('xp', max(xp), 'coins', max(coins), 'wins', count(*)) end
        from public.boss_wins where student_id = p_student and boss_id = p_boss $$;

create or replace function public.student_boss(p_token text, p_boss text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students;
begin
  s := public._student_from(p_token);
  return jsonb_build_object('me', public._student_card(s.id, false) || jsonb_build_object('coins', s.coins),
    'open', (select public._lesson_open(g.lesson) from public.games g where g.id = p_boss), 'best', public._boss_best(s.id, p_boss));
end $$;

create or replace function public.student_boss_win(p_token text, p_boss text, p_run uuid, p_hearts integer, p_hits integer, p_tries integer, p_conts integer, p_secs integer) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students; b public.bosses; g public.games; w public.boss_wins; k numeric; x integer; c integer; bx integer; bc integer; n integer; lvl0 integer; bname text;
begin
  s := public._student_from(p_token);
  select * into b from public.bosses where id = p_boss;
  if not found or p_run is null then raise exception 'Такого боса немає.' using errcode = 'P0001', hint = 'game'; end if;
  select * into g from public.games where id = b.id;
  perform 1 from public.students where id = s.id for update;   -- два запити поспіль не дадуть подвійної нагороди
  select * into s from public.students where id = s.id; lvl0 := public.level_of(s.xp);
  select * into w from public.boss_wins where run = p_run;
  if found then
    if w.student_id <> s.id or w.boss_id <> b.id then raise exception 'Цей бій уже зараховано.' using errcode = 'P0001', hint = 'game'; end if;
  else
    if not public._lesson_open(g.lesson) then
      raise exception 'Цей урок поки що закритий вчителем.' using errcode = 'P0001', hint = 'closed';
    end if;
    if p_hearts is null or p_hearts not between 1 and b.hearts or p_hits is null or p_hits < b.hits or p_tries is null or p_tries < p_hits
       or p_tries > 1000 or p_conts is null or p_conts < 0 then
      raise exception 'Цей бій не схожий на справжній.' using errcode = 'P0001', hint = 'game';
    end if;
    -- та сама формула, що й у boss/src/main.js: 60% серця, 40% влучність понад 40%, мінус чверть за кожне продовження
    k := least(1, greatest(0, p_hearts::numeric / b.hearts * .6 + greatest(0, p_hits::numeric / p_tries - .4) / .6 * .4 - p_conts * .25));
    k := round(k * 10) / 10;
    x := round(b.xp_min + (b.xp_max - b.xp_min) * k); c := round(b.coins_min + (b.coins_max - b.coins_min) * k);
    select coalesce(max(xp), 0), coalesce(max(coins), 0), count(*) into bx, bc, n from public.boss_wins where student_id = s.id and boss_id = b.id;
    insert into public.boss_wins (run, student_id, boss_id, hearts, hits, tries, conts, secs, xp, coins, d_xp, d_coins, first)
    values (p_run, s.id, b.id, p_hearts, p_hits, p_tries, least(p_conts, 1000), least(greatest(coalesce(p_secs, 0), 0), 86400), x, c, greatest(0, x - bx), greatest(0, c - bc), n = 0)
    returning * into w;
    if w.d_xp > 0 or w.d_coins > 0 then
      perform public._award(s.id, w.d_xp, w.d_coins, case when w.first then 'Перемога: ' else 'Кращий результат: ' end || g.title, 'game');
    end if;
    insert into public.game_results as r (student_id, game_id, stars, best_score, updated_at)
    values (s.id, b.id, case when k > .85 then 3 when k > .55 then 2 else 1 end, x, clock_timestamp())
    on conflict (student_id, game_id) do update set stars = greatest(r.stars, excluded.stars), best_score = greatest(r.best_score, excluded.best_score), plays = r.plays + 1, updated_at = excluded.updated_at;
    if w.first and g.badge_id is not null then
      insert into public.student_badges (student_id, badge_id, reason) values (s.id, g.badge_id, 'Перемога: ' || g.title) on conflict do nothing;
      if found then
        select name into bname from public.badges where id = g.badge_id;
        insert into public.ledger (student_id, reason, source) values (s.id, 'Бейдж «' || bname || '»: ' || g.title, 'badge');
      end if;
    end if;
    select * into s from public.students where id = s.id;
  end if;
  return jsonb_build_object('xp', w.d_xp, 'coins', w.d_coins, 'score_xp', w.xp, 'score_coins', w.coins, 'first', w.first,
    'best', public._boss_best(s.id, b.id), 'level_before', lvl0, 'level_after', public.level_of(s.xp),
    'me', public._student_card(s.id, false) || jsonb_build_object('coins', s.coins));
end $$;

do $$
declare fn text;
begin
  revoke all on function public._boss_best(uuid, text) from public, anon, authenticated;
  foreach fn in array array['student_boss(text, text)', 'student_boss_win(text, text, uuid, integer, integer, integer, integer, integer)'] loop
    execute 'revoke all on function public.' || fn || ' from public, anon, authenticated';
    execute 'grant execute on function public.' || fn || ' to anon, authenticated';
  end loop;
end $$;
