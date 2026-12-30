-- ============================================================
-- in4 · Етап 38: картки улюбленців, які налаштовує вчитель.
-- Тексти за замовчуванням живуть у app/assets/pets/cards.js; тут лише правки. Учням поки нічого не віддаємо.
-- ============================================================
create table public.pet_cards (
  id text primary key check (id ~ '^[a-z0-9-]{1,30}$'),
  card jsonb,
  sort integer,
  updated_at timestamptz not null default now()
);
alter table public.pet_cards enable row level security;
revoke all on public.pet_cards from anon, authenticated;

create or replace function public.admin_pets(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'card', card, 'sort', sort) order by sort nulls last, id) from public.pet_cards), '[]'::jsonb);
end $$;

-- p_card = null → повернути картку до початкової
create or replace function public.admin_save_pet(p_token text, p_id text, p_card jsonb) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare c jsonb; ph jsonb;
begin
  perform public._admin_from(p_token);
  if coalesce(p_id, '') !~ '^[a-z0-9-]{1,30}$' then raise exception 'Невідомий улюбленець.' using errcode = 'P0001'; end if;
  if p_card is not null and jsonb_typeof(p_card) = 'object' then
    if nullif(btrim(p_card->>'name'), '') is null then raise exception 'Вкажіть імʼя улюбленця.' using errcode = 'P0001'; end if;
    if coalesce(p_card->>'rarity', '') not in ('common', 'rare', 'epic', 'legend') then raise exception 'Невідома рідкісність.' using errcode = 'P0001'; end if;
    if coalesce(p_card->>'bg', '') !~ '^#[0-9a-fA-F]{6}$' then raise exception 'Перевірте колір картки.' using errcode = 'P0001'; end if;
    if coalesce(p_card->>'size', '1') !~ '^\d(\.\d{1,3})?$' or coalesce(p_card->>'turn', '0') !~ '^-?\d{1,3}$' then raise exception 'Перевірте розмір і поворот.' using errcode = 'P0001'; end if;
    select coalesce(jsonb_agg(left(btrim(v), 60) order by n), '[]'::jsonb) into ph from (
      select v, n from jsonb_array_elements_text(case when jsonb_typeof(p_card->'phrases') = 'array' then p_card->'phrases' else '[]'::jsonb end) with ordinality x(v, n)
      where btrim(v) <> '' order by n limit 8) q;
    c := jsonb_build_object('name', left(btrim(p_card->>'name'), 24), 'rarity', p_card->>'rarity', 'bg', lower(p_card->>'bg'),
      'text', left(btrim(coalesce(p_card->>'text', '')), 160), 'phrases', ph,
      'size', least(1.4, greatest(.6, coalesce((p_card->>'size')::numeric, 1))),
      'turn', least(180, greatest(-180, coalesce((p_card->>'turn')::integer, 0))),
      'on', coalesce((p_card->>'on') <> 'false', true));
  end if;
  insert into public.pet_cards (id, card) values (p_id, c)
    on conflict (id) do update set card = excluded.card, updated_at = now();
end $$;

create or replace function public.admin_order_pets(p_token text, p_ids text[]) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  if coalesce(array_length(p_ids, 1), 0) not between 1 and 50 then raise exception 'Порожній порядок.' using errcode = 'P0001'; end if;
  insert into public.pet_cards (id, sort) select distinct on (v) v, n::integer from unnest(p_ids) with ordinality x(v, n) order by v, n
    on conflict (id) do update set sort = excluded.sort, updated_at = now();
end $$;

do $$
declare fn text;
begin
  foreach fn in array array['admin_pets(text)', 'admin_save_pet(text, text, jsonb)', 'admin_order_pets(text, text[])'] loop
    execute 'revoke all on function public.' || fn || ' from public, anon, authenticated';
    execute 'grant execute on function public.' || fn || ' to anon, authenticated';
  end loop;
end $$;
