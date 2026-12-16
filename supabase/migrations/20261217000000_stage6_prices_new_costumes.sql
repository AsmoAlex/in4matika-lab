-- ============================================================
-- in4 lab · Етап 6: ціни за новою економікою + 3 нові костюми.
-- Назви й описи, які вчитель змінив у панелі, не чіпаємо — лише ціни.
-- ============================================================
update public.items i set price = v.price
  from (values
    ('costume-pumpkin', 220), ('costume-mummy', 240), ('costume-astro', 280),
    ('costume-angler', 340), ('costume-67', 360), ('costume-icezombie', 380),
    ('costume-king', 600), ('costume-wizard', 650),
    ('badge-ghost', 110), ('bg-winter', 200), ('bg-hell', 320)
  ) as v(id, price)
 where i.id = v.id;

insert into public.items (id, kind, name, description, price, min_level, rarity, sort) values
  ('costume-kawaii', 'costume', 'Аніме-няшка', 'Котячі вушка, великий бант, рюші і сердечка навколо', 240, 2, 'rare', 150),
  ('costume-rock',   'costume', 'Неформал',    'Малинове волосся, пірсинг, шипи й заклепки. Рок!',     300, 3, 'rare', 151),
  ('costume-kpop',   'costume', 'K-pop Айдол', 'Сценічний образ, пастельне волосся, мікрофон і танець', 360, 3, 'epic', 152)
on conflict (id) do nothing;

update public.app_meta set value = 'v6-prices', updated_at = now() where key = 'schema';
