-- ============================================================
-- in4 lab · Етап 15: конструктор бейджів і сповіщення (дропи).
--  • badges.design — дизайн із конструктора (форма, кольори,
--    напис, емодзі/текст/зображення). Самі дизайни віддаються
--    окремо (badge_designs) і кешуються в браузері, щоб рейтинг
--    і картки учнів не тягали картинки щоразу.
--  • announcements — новини/дропи: чернетка → публікація,
--    поп-ап при першому вході після публікації, блок на головній,
--    окрема сторінка новини; статистика переглядів.
-- ============================================================

-- ---------- конструктор бейджів ----------
alter table public.badges add column if not exists design jsonb;
alter table public.badges add column if not exists updated_at timestamptz not null default now();

-- усі дизайни з конструктора одним пакетом; якщо версія в кеші збігається — лише версія
create or replace function public.badge_designs(p_ver text default null) returns jsonb
language plpgsql stable security definer set search_path = public, extensions
as $$
declare v text;
begin
  select coalesce(md5(string_agg(id || ':' || updated_at::text, ',' order by id)), '0') into v
    from public.badges where design is not null;
  if p_ver is not null and p_ver = v then
    return jsonb_build_object('ver', v);
  end if;
  return jsonb_build_object('ver', v, 'designs', coalesce((
    select jsonb_object_agg(id, design) from public.badges where design is not null), '{}'::jsonb));
end $$;

create or replace function public.admin_save_badge_v2(p_token text, p_id text, p_name text, p_emoji text,
  p_description text, p_color text, p_design jsonb) returns text
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare bid text := coalesce(nullif(btrim(p_id), ''), 'b-' || substr(md5(random()::text), 1, 8));
begin
  perform public._admin_from(p_token);
  if length(btrim(coalesce(p_name, ''))) < 2 then
    raise exception 'Вкажіть назву бейджа.' using errcode = 'P0001';
  end if;
  if p_design is not null then
    if jsonb_typeof(p_design) <> 'object' then
      raise exception 'Неправильний дизайн бейджа.' using errcode = 'P0001';
    end if;
    if octet_length(p_design::text) > 300000 then
      raise exception 'Зображення завелике — оберіть менше або обріжте його.' using errcode = 'P0001';
    end if;
    if coalesce(p_design->>'img', '') <> '' and p_design->>'img' !~ '^data:image/(png|jpeg|webp);base64,' then
      raise exception 'Зображення має бути PNG, JPEG або WebP.' using errcode = 'P0001';
    end if;
  end if;
  insert into public.badges (id, name, emoji, description, color, design, art, updated_at)
  values (bid, btrim(p_name), coalesce(nullif(btrim(p_emoji), ''), '🏅'), coalesce(btrim(p_description), ''),
          coalesce(nullif(p_color, ''), 'lime'), p_design, case when p_design is not null then 'custom' end, now())
  on conflict (id) do update set name = excluded.name, emoji = excluded.emoji,
    description = excluded.description, color = excluded.color, design = excluded.design,
    art = case when excluded.design is not null then 'custom'
               when public.badges.art = 'custom' then null else public.badges.art end,
    updated_at = now();
  return bid;
end $$;

-- ---------- сповіщення / дропи ----------
create table if not exists public.announcements (
  id uuid primary key default gen_random_uuid(),
  kind text not null default 'drop' check (kind in ('drop', 'update', 'news', 'event')),
  title text not null,
  summary text not null default '',
  body text not null default '',
  emoji text not null default '🚀',
  color text not null default 'blue',
  cover text,                       -- data:image/... (необов'язково)
  link_url text,                    -- власна сторінка; порожньо — вбудована novyny.html?id=
  cta text not null default 'Детальніше',
  show_popup boolean not null default true,
  show_home boolean not null default true,
  pinned boolean not null default false,
  published_at timestamptz,         -- null — чернетка
  expires_at timestamptz,           -- після цієї дати не показується
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.announcements enable row level security;

create table if not exists public.announcement_views (
  student_id uuid not null references public.students on delete cascade,
  ann_id uuid not null references public.announcements on delete cascade,
  seen_at timestamptz not null default now(),
  opened_at timestamptz,
  primary key (student_id, ann_id)
);
alter table public.announcement_views enable row level security;

create or replace function public._ann_live(a public.announcements) returns boolean
language sql stable
as $$ select a.published_at is not null and a.published_at <= now() and (a.expires_at is null or a.expires_at > now()) $$;

create or replace function public._ann_json(a public.announcements, p_full boolean) returns jsonb
language sql stable
as $$
  select jsonb_build_object('id', a.id, 'kind', a.kind, 'title', a.title, 'summary', a.summary,
    'emoji', a.emoji, 'color', a.color, 'cover', a.cover, 'link_url', a.link_url, 'cta', a.cta,
    'pinned', a.pinned, 'published_at', a.published_at)
    || case when p_full then jsonb_build_object('body', a.body) else '{}'::jsonb end
$$;

-- кабінет учня: поп-ап (найсвіжіша непрочитана) + стрічка
create or replace function public.student_news(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students; pop jsonb;
begin
  s := public._student_from(p_token);
  select public._ann_json(a, true) into pop
    from public.announcements a
   where public._ann_live(a) and a.show_popup and a.published_at > now() - interval '30 days'
     and not exists (select 1 from public.announcement_views v where v.ann_id = a.id and v.student_id = s.id)
   order by a.published_at desc limit 1;
  return jsonb_build_object('popup', pop, 'list', coalesce((
    select jsonb_agg(t.x order by t.pinned desc, t.published_at desc)
      from (select public._ann_json(a, false) || jsonb_build_object('seen',
                     exists (select 1 from public.announcement_views v where v.ann_id = a.id and v.student_id = s.id)) as x,
                   a.pinned, a.published_at
              from public.announcements a where public._ann_live(a) and a.show_home
             order by a.pinned desc, a.published_at desc limit 8) t), '[]'::jsonb));
end $$;

create or replace function public.student_news_seen(p_token text, p_id uuid, p_opened boolean default false) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students;
begin
  s := public._student_from(p_token);
  if not exists (select 1 from public.announcements a where a.id = p_id and public._ann_live(a)) then return; end if;
  insert into public.announcement_views (student_id, ann_id, opened_at)
  values (s.id, p_id, case when p_opened then now() end)
  on conflict (student_id, ann_id) do update
    set opened_at = coalesce(public.announcement_views.opened_at, excluded.opened_at);
end $$;

-- публічно: для головної сайту і сторінки новини
create or replace function public.news_public(p_limit integer default 6) returns jsonb
language sql stable security definer set search_path = public, extensions
as $$
  select coalesce(jsonb_agg(t.x order by t.pinned desc, t.published_at desc), '[]'::jsonb)
    from (select public._ann_json(a, false) as x, a.pinned, a.published_at
            from public.announcements a where public._ann_live(a) and a.show_home
           order by a.pinned desc, a.published_at desc limit least(greatest(coalesce(p_limit, 6), 1), 20)) t
$$;

create or replace function public.news_get(p_id uuid) returns jsonb
language sql stable security definer set search_path = public, extensions
as $$
  select public._ann_json(a, true) from public.announcements a where a.id = p_id and public._ann_live(a)
$$;

-- адмінка
create or replace function public.admin_news(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare total integer;
begin
  perform public._admin_from(p_token);
  select count(*) into total from public.students where not test_account and not blocked;
  return jsonb_build_object('students', total, 'list', coalesce((
    select jsonb_agg(to_jsonb(a) || jsonb_build_object(
      'live', public._ann_live(a),
      'seen', (select count(*) from public.announcement_views v join public.students st on st.id = v.student_id
                where v.ann_id = a.id and not st.test_account),
      'opened', (select count(*) from public.announcement_views v join public.students st on st.id = v.student_id
                  where v.ann_id = a.id and v.opened_at is not null and not st.test_account))
      order by a.published_at desc nulls first, a.created_at desc)
    from public.announcements a), '[]'::jsonb));
end $$;

create or replace function public.admin_news_save(p_token text, p_id uuid, p jsonb) returns uuid
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare nid uuid := coalesce(p_id, gen_random_uuid());
begin
  perform public._admin_from(p_token);
  if length(btrim(coalesce(p->>'title', ''))) < 2 then
    raise exception 'Вкажіть заголовок.' using errcode = 'P0001';
  end if;
  if octet_length(coalesce(p->>'cover', '')) > 400000 then
    raise exception 'Обкладинка завелика — оберіть менше зображення.' using errcode = 'P0001';
  end if;
  if coalesce(p->>'cover', '') <> '' and p->>'cover' !~ '^data:image/(png|jpeg|webp);base64,' then
    raise exception 'Обкладинка має бути PNG, JPEG або WebP.' using errcode = 'P0001';
  end if;
  if coalesce(p->>'link_url', '') <> '' and p->>'link_url' !~ '^(https://|/|\./|\.\./)' then
    raise exception 'Посилання має починатися з https:// або /' using errcode = 'P0001';
  end if;
  insert into public.announcements as a (id, kind, title, summary, body, emoji, color, cover, link_url, cta,
                                         show_popup, show_home, pinned, expires_at)
  values (nid, coalesce(nullif(p->>'kind', ''), 'drop'), btrim(p->>'title'), coalesce(btrim(p->>'summary'), ''),
          coalesce(p->>'body', ''), coalesce(nullif(btrim(p->>'emoji'), ''), '🚀'), coalesce(nullif(p->>'color', ''), 'blue'),
          nullif(p->>'cover', ''), nullif(btrim(p->>'link_url'), ''), coalesce(nullif(btrim(p->>'cta'), ''), 'Детальніше'),
          coalesce((p->>'show_popup')::boolean, true), coalesce((p->>'show_home')::boolean, true),
          coalesce((p->>'pinned')::boolean, false), nullif(p->>'expires_at', '')::timestamptz)
  on conflict (id) do update set kind = excluded.kind, title = excluded.title, summary = excluded.summary,
    body = excluded.body, emoji = excluded.emoji, color = excluded.color, cover = excluded.cover,
    link_url = excluded.link_url, cta = excluded.cta, show_popup = excluded.show_popup,
    show_home = excluded.show_home, pinned = excluded.pinned, expires_at = excluded.expires_at, updated_at = now();
  return nid;
end $$;

-- p_on: опублікувати/зняти; p_again: показати поп-ап знову всім (скидає перегляди)
create or replace function public.admin_news_publish(p_token text, p_id uuid, p_on boolean, p_again boolean default false) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  if p_on then
    update public.announcements set published_at = case when p_again or published_at is null then now() else published_at end,
      updated_at = now() where id = p_id;
    if p_again then delete from public.announcement_views where ann_id = p_id; end if;
  else
    update public.announcements set published_at = null, updated_at = now() where id = p_id;
  end if;
end $$;

create or replace function public.admin_news_delete(p_token text, p_id uuid) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  delete from public.announcements where id = p_id;
end $$;

-- ---------- доступи ----------
revoke all on function public.badge_designs(text) from public, anon, authenticated;
revoke all on function public.admin_save_badge_v2(text, text, text, text, text, text, jsonb) from public, anon, authenticated;
revoke all on function public._ann_live(public.announcements) from public, anon, authenticated;
revoke all on function public._ann_json(public.announcements, boolean) from public, anon, authenticated;
revoke all on function public.student_news(text) from public, anon, authenticated;
revoke all on function public.student_news_seen(text, uuid, boolean) from public, anon, authenticated;
revoke all on function public.news_public(integer) from public, anon, authenticated;
revoke all on function public.news_get(uuid) from public, anon, authenticated;
revoke all on function public.admin_news(text) from public, anon, authenticated;
revoke all on function public.admin_news_save(text, uuid, jsonb) from public, anon, authenticated;
revoke all on function public.admin_news_publish(text, uuid, boolean, boolean) from public, anon, authenticated;
revoke all on function public.admin_news_delete(text, uuid) from public, anon, authenticated;
grant execute on function public.badge_designs(text) to anon, authenticated;
grant execute on function public.admin_save_badge_v2(text, text, text, text, text, text, jsonb) to anon, authenticated;
grant execute on function public.student_news(text) to anon, authenticated;
grant execute on function public.student_news_seen(text, uuid, boolean) to anon, authenticated;
grant execute on function public.news_public(integer) to anon, authenticated;
grant execute on function public.news_get(uuid) to anon, authenticated;
grant execute on function public.admin_news(text) to anon, authenticated;
grant execute on function public.admin_news_save(text, uuid, jsonb) to anon, authenticated;
grant execute on function public.admin_news_publish(text, uuid, boolean, boolean) to anon, authenticated;
grant execute on function public.admin_news_delete(text, uuid) to anon, authenticated;
