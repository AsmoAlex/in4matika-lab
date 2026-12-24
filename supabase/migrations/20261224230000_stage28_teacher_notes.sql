-- Етап 28: характеристика учня від учителя — суб'єктивні спостереження для зіставлення з даними платформи.
-- Бачить лише вчитель: жодна учнівська функція цю таблицю не читає. Видаляється разом з учнем.
create table public.teacher_notes (
  student_id uuid primary key references public.students on delete cascade,
  tags text[] not null default '{}' check (cardinality(tags) <= 20),
  grade text check (grade in ('10-12', '7-9', '2-6')),
  comment text not null default '' check (length(comment) <= 500),
  behavior text not null default '' check (length(behavior) <= 1500),
  mood text not null default '' check (length(mood) <= 1500),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.teacher_notes enable row level security;
revoke all on public.teacher_notes from anon, authenticated;

create or replace function public.admin_notes(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  return coalesce((select jsonb_agg(to_jsonb(n)) from public.teacher_notes n), '[]'::jsonb);
end $$;

-- усе порожнє = характеристику прибрано
create or replace function public.admin_note_save(p_token text, p_student uuid, p_tags text[], p_grade text, p_comment text, p_behavior text, p_mood text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare tg text[]; n public.teacher_notes; c text := btrim(coalesce(p_comment, '')); b text := btrim(coalesce(p_behavior, '')); m text := btrim(coalesce(p_mood, ''));
begin
  perform public._admin_from(p_token);
  if not exists (select 1 from public.students where id = p_student) then raise exception 'Учня не знайдено.' using errcode = 'P0001'; end if;
  select coalesce(array_agg(x.t order by x.o), '{}') into tg from (
    select distinct on (lower(q.t)) q.t, q.o from (select left(btrim(regexp_replace(u, '\s+', ' ', 'g')), 40) t, o from unnest(coalesce(p_tags, '{}')) with ordinality z(u, o)) q where q.t <> '' order by lower(q.t), q.o) x;
  if cardinality(tg) > 20 then raise exception 'Не більше 20 характеристик.' using errcode = 'P0001'; end if;
  if nullif(p_grade, '') is not null and p_grade not in ('10-12', '7-9', '2-6') then raise exception 'Невідомий діапазон оцінок.' using errcode = 'P0001'; end if;
  if cardinality(tg) = 0 and nullif(p_grade, '') is null and c = '' and b = '' and m = '' then
    delete from public.teacher_notes where student_id = p_student; return null;
  end if;
  insert into public.teacher_notes as t (student_id, tags, grade, comment, behavior, mood) values (p_student, tg, nullif(p_grade, ''), left(c, 500), left(b, 1500), left(m, 1500))
  on conflict (student_id) do update set tags = excluded.tags, grade = excluded.grade, comment = excluded.comment, behavior = excluded.behavior, mood = excluded.mood, updated_at = now()
  returning * into n;
  return to_jsonb(n);
end $$;

do $$
declare fn text;
begin
  foreach fn in array array['admin_notes(text)', 'admin_note_save(text, uuid, text[], text, text, text, text)'] loop
    execute 'revoke all on function public.' || fn || ' from public, anon, authenticated';
    execute 'grant execute on function public.' || fn || ' to anon, authenticated';
  end loop;
end $$;
