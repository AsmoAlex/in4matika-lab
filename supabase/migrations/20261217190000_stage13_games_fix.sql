-- Етап 13: назва гри уроку 3, ліміт частоти за реальним часом.
update public.games set title = 'Що скаже програма' where id = 'g3-input';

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
  if found and r.updated_at > clock_timestamp() - interval '3 seconds' then
    raise exception 'Не так швидко 🙂' using errcode = 'P0001', hint = 'rate';
  end if;
  lvl0 := public.level_of(s.xp);
  if not found then
    insert into public.game_results (student_id, game_id, stars, best_score, updated_at) values (s.id, g.id, st, coalesce(p_score, 0), clock_timestamp());
    dx := g.xp; dc := g.coins;
    if st = 3 and g.bonus3 > 0 then dc := dc + g.bonus3; update public.game_results set bonus_paid = true where student_id = s.id and game_id = g.id; end if;
  else
    if st = 3 and not r.bonus_paid and g.bonus3 > 0 then dc := g.bonus3; end if;
    update public.game_results set stars = greatest(stars, st), best_score = greatest(best_score, coalesce(p_score, 0)),
      plays = plays + 1, updated_at = clock_timestamp(), bonus_paid = bonus_paid or (st = 3 and g.bonus3 > 0)
     where student_id = s.id and game_id = g.id;
  end if;
  if dx > 0 or dc > 0 then perform public._award(s.id, dx, dc, 'Гра: ' || g.title, 'game'); end if;
  select * into s from public.students where id = s.id;
  return jsonb_build_object('xp', dx, 'coins', dc, 'level_before', lvl0, 'level_after', public.level_of(s.xp),
    'me', public._student_card(s.id, false) || jsonb_build_object('coins', s.coins));
end $$;

