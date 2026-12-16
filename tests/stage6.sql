-- Ціни та нові костюми. Відкочується.
do $$
declare r text := E'\n';
begin
  r := r || (select string_agg(id || '=' || price || '/L' || min_level || '/' || rarity, ', ' order by sort, id) from public.items where id in ('costume-kawaii','costume-rock','costume-kpop','costume-king','costume-wizard','bg-winter','badge-ghost','costume-frog'));
  raise exception 'ЕТАП 6 (скасовано):%', r;
end $$;
-- Thu Dec 17 00:06:13 EET 2026
