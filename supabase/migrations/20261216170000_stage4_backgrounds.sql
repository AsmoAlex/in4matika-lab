-- ============================================================
-- in4 lab · Етап 4: фони для персонажа (новий вид товару 'bg').
-- Фон зберігається в avatar->'bg' і не губиться при зміні кольорів.
-- ============================================================
insert into public.items (id, kind, name, description, price, min_level, rarity, sort) values
  ('bg-lesson', 'bg', 'На уроці',   'Дерев''яна парта і моноблок — як у нашому класі', 120, 1, 'common', 300),
  ('bg-winter', 'bg', 'Зимовий',    'Казкові замети, ялинки і лапатий сніг',          150, 1, 'rare',   310),
  ('bg-space',  'bg', 'Космічний',  'Поверхня Місяця у фіолетовому космосі',          220, 2, 'rare',   320),
  ('bg-hell',   'bg', 'Пекельний',  'Темрява і полум''я по краях',                     300, 3, 'epic',   330),
  ('bg-disco',  'bg', 'Disco',      'Кольори змінюються, як на справжній дискотеці',  450, 4, 'legend', 340)
on conflict (id) do nothing;

create or replace function public.student_set_avatar(p_token text, p_hoodie text, p_accent text,
  p_shoes text, p_emotion text, p_costume text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students; lv integer; c text;
begin
  s := public._student_from(p_token);
  lv := public.level_of(s.xp);
  foreach c in array array[p_hoodie, p_accent, p_shoes] loop
    if public._color_level(c) is null then
      raise exception 'Невідомий колір.' using errcode = 'P0001';
    end if;
    if public._color_level(c) > lv then
      raise exception 'Цей колір відкриється на % рівні.', public._color_level(c) using errcode = 'P0001';
    end if;
  end loop;
  if public._emotion_level(p_emotion) is null then
    raise exception 'Невідома емоція.' using errcode = 'P0001';
  end if;
  if public._emotion_level(p_emotion) > lv then
    raise exception 'Ця емоція відкриється на % рівні.', public._emotion_level(p_emotion) using errcode = 'P0001';
  end if;
  if nullif(p_costume, '') is not null and not exists (
       select 1 from public.student_items si join public.items i on i.id = si.item_id
        where si.student_id = s.id and si.item_id = p_costume and i.kind = 'costume') then
    raise exception 'Спершу купи цей костюм у магазині.' using errcode = 'P0001';
  end if;
  update public.students set avatar = jsonb_build_object(
    'hoodie', p_hoodie, 'accent', p_accent, 'shoes', p_shoes, 'emotion', p_emotion,
    'costume', nullif(p_costume, ''))
    || case when avatar ? 'bg' then jsonb_build_object('bg', avatar->'bg') else '{}'::jsonb end
   where id = s.id;
  return public.student_me(p_token);
end $$;

create or replace function public.student_set_bg(p_token text, p_bg text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students;
begin
  s := public._student_from(p_token);
  if nullif(p_bg, '') is null then
    update public.students set avatar = avatar - 'bg' where id = s.id;
  else
    if not exists (select 1 from public.student_items si join public.items i on i.id = si.item_id
                    where si.student_id = s.id and si.item_id = p_bg and i.kind = 'bg') then
      raise exception 'Спершу купи цей фон у магазині.' using errcode = 'P0001';
    end if;
    update public.students set avatar = avatar || jsonb_build_object('bg', p_bg) where id = s.id;
  end if;
  return public.student_me(p_token);
end $$;

create or replace function public.admin_take_item(p_token text, p_student uuid, p_item text) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  delete from public.student_items where student_id = p_student and item_id = p_item;
  update public.students set avatar = avatar - 'costume' where id = p_student and avatar->>'costume' = p_item;
  update public.students set avatar = avatar - 'bg' where id = p_student and avatar->>'bg' = p_item;
end $$;

revoke all on function public.student_set_bg(text, text) from public, anon, authenticated;
grant execute on function public.student_set_bg(text, text) to anon, authenticated;
update public.app_meta set value = 'v4-backgrounds', updated_at = now() where key = 'schema';
