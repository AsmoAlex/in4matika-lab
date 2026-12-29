-- Етап 35d: тривоги тепер надходять самі — ручна позначка 29.12 від 12:45 і проба запитів більше не потрібні.
delete from public.lesson_breaks where reason = 'Тривога' and start_at = timestamp '2026-12-29 12:45' at time zone 'Europe/Kyiv' and end_at is null
   and exists (select 1 from public.air_alarms where start_at <= timestamp '2026-12-29 12:45' at time zone 'Europe/Kyiv' and coalesce(end_at, 'infinity') > timestamp '2026-12-29 12:45' at time zone 'Europe/Kyiv');
drop table public.air_probe;
