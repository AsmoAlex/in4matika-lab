-- Етап 24: уроки в меню одним списком за порядком; новий тип уроку «boss» (боссфайт). Бос закритий: бачить лише вчитель.
alter table public.lessons drop constraint if exists lessons_kind_check;
alter table public.lessons add constraint lessons_kind_check check (kind in ('lesson', 'practice', 'lab', 'boss'));

insert into public.lessons (id, title, kind, url, open, sort) values
  ('boss1', 'Урок 5 · Бос №1 – Краб-404', 'boss', 'boss-01.html', false, 5)
on conflict (id) do nothing;

update public.lessons l set title = v.title, sort = v.sort
  from (values ('urok1', 'Урок 1 · Привіт, Python!', 1), ('pr17', 'Урок 2 · Практична №17', 2),
               ('lab1', 'Урок 3 · Лабораторія 1.0', 3), ('urok3', 'Урок 4 · Введення даних і арифметика', 4),
               ('urok4', 'Урок 6 · Модулі math і random', 6), ('pr18', 'Урок 7 · Практична №18', 7)) v(id, title, sort)
 where l.id = v.id;
