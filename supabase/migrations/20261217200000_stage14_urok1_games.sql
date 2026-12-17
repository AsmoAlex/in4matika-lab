-- Урок 1: ігри «Робот-бутерброд» і «Робот Байт» приносять XP і Байтси
insert into public.games (id, lesson, title, xp, coins, bonus3, sort) values
  ('g1-burger', 'urok1', 'Робот-бутерброд', 10, 5, 5, 1),
  ('g1-robot', 'urok1', 'Робот Байт', 15, 5, 5, 2)
on conflict (id) do update set lesson = excluded.lesson, title = excluded.title, xp = excluded.xp, coins = excluded.coins, bonus3 = excluded.bonus3, sort = excluded.sort;
