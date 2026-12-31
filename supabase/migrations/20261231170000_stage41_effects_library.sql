-- Етап 41: ефекти для персонажа (новий вид товару 'effect', ключ avatar->'effect')
-- і запуск фонів, ефектів та бейджів із бібліотеки «В розробці». Сама міграція нічого учням не показує.
create or replace function public.student_set_effect(p_token text, p_effect text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students;
begin
  s := public._student_from(p_token);
  if nullif(p_effect, '') is null then
    update public.students set avatar = avatar - 'effect' where id = s.id;
  else
    if not exists (select 1 from public.student_items si join public.items i on i.id = si.item_id
                    where si.student_id = s.id and si.item_id = p_effect and i.kind = 'effect') then
      raise exception 'Спершу купи цей ефект у магазині.' using errcode = 'P0001';
    end if;
    update public.students set avatar = avatar || jsonb_build_object('effect', p_effect) where id = s.id;
  end if;
  return public.student_me(p_token);
end $$;

-- зміна кольорів чи костюма не має знімати ефект (як і фон); забрати товар — знімаємо й ефект; аналітика рахує, хто носить
do $$
declare d text; n text;
begin
  d := pg_get_functiondef('public.student_set_avatar(text, text, text, text, text, text)'::regprocedure);
  n := replace(d, $q$|| case when avatar ? 'bg' then jsonb_build_object('bg', avatar->'bg') else '{}'::jsonb end$q$,
    $q$|| case when avatar ? 'bg' then jsonb_build_object('bg', avatar->'bg') else '{}'::jsonb end
    || case when avatar ? 'effect' then jsonb_build_object('effect', avatar->'effect') else '{}'::jsonb end$q$);
  if n = d then raise exception 'student_set_avatar: не знайдено місце для ефекту'; end if; execute n;
  d := pg_get_functiondef('public.admin_take_item(text, uuid, text)'::regprocedure);
  n := replace(d, $q$and avatar->>'bg' = p_item;$q$, $q$and avatar->>'bg' = p_item;
  update public.students set avatar = avatar - 'effect' where id = p_student and avatar->>'effect' = p_item;$q$);
  if n = d then raise exception 'admin_take_item: не знайдено місце для ефекту'; end if; execute n;
  for d in select pg_get_functiondef(oid) from pg_proc where proname = 'admin_analytics' and pronamespace = 'public'::regnamespace loop
    n := replace(d, $q$or st.avatar->>'bg' = i.id$q$, $q$or st.avatar->>'bg' = i.id or st.avatar->>'effect' = i.id$q$); if n <> d then execute n; end if;
  end loop;
end $$;

create or replace function public.admin_launch_item(p_token text, p_kind text, p_id text, p_name text, p_description text,
  p_price integer, p_min_level integer, p_rarity text, p_active boolean) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  if ((p_kind = 'bg' and p_id ~ '^bg-[a-z0-9-]{2,30}$') or (p_kind = 'effect' and p_id ~ '^effect-[a-z0-9-]{2,30}$')) is not true then raise exception 'Невідомий товар.' using errcode = 'P0001'; end if;
  if nullif(btrim(p_name), '') is null then raise exception 'Вкажіть назву.' using errcode = 'P0001'; end if;
  if p_price is null or p_price < 0 then raise exception 'Вкажіть ціну.' using errcode = 'P0001'; end if;
  if coalesce(p_rarity, '') not in ('common', 'rare', 'epic', 'legend') then raise exception 'Невідома рідкісність.' using errcode = 'P0001'; end if;
  if exists (select 1 from public.items where id = p_id) then raise exception 'Це вже запущено: змінюйте товар у вкладці «Магазин».' using errcode = 'P0001'; end if;
  insert into public.items (id, kind, name, description, price, min_level, rarity, active, sort)
    values (p_id, p_kind, left(btrim(p_name), 40), left(coalesce(btrim(p_description), ''), 120), p_price, greatest(1, coalesce(p_min_level, 1)), p_rarity, coalesce(p_active, true),
      coalesce((select max(sort) + 1 from public.items where kind = p_kind), 400));
end $$;

-- бейдж із бібліотеки: з'являється у вкладці «Бейджі», за бажанням одразу в магазині
create or replace function public.admin_launch_badge(p_token text, p_id text, p_name text, p_description text,
  p_price integer, p_min_level integer, p_rarity text, p_shop boolean) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  if coalesce(p_id, '') !~ '^[a-z0-9-]{2,30}$' then raise exception 'Невідомий бейдж.' using errcode = 'P0001'; end if;
  if length(btrim(coalesce(p_name, ''))) < 2 then raise exception 'Вкажіть назву бейджа.' using errcode = 'P0001'; end if;
  if exists (select 1 from public.badges where id = p_id) then raise exception 'Цей бейдж уже додано: він у вкладці «Бейджі».' using errcode = 'P0001'; end if;
  insert into public.badges (id, name, description, art) values (p_id, left(btrim(p_name), 40), left(coalesce(btrim(p_description), ''), 160), p_id);
  if coalesce(p_shop, false) then perform public.admin_badges_to_shop(p_token, array[p_id], true, p_price, p_min_level, p_rarity); end if;
end $$;

do $$
declare fn text;
begin
  foreach fn in array array['student_set_effect(text, text)', 'admin_launch_item(text, text, text, text, text, integer, integer, text, boolean)',
      'admin_launch_badge(text, text, text, text, integer, integer, text, boolean)'] loop
    execute 'revoke all on function public.' || fn || ' from public, anon, authenticated';
    execute 'grant execute on function public.' || fn || ' to anon, authenticated';
  end loop;
end $$;
