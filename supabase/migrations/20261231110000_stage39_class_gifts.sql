-- Етап 39: сповіщення для окремих класів і подарунок Байтсів.
-- by_class — сповіщення бачать лише класи зі списку classes (учитель надсилає кожному окремо); 'ТЕСТ' — тільки тестові акаунти.
-- coins > 0 — у вікні є кнопка «Забрати»: Байтси нараховуються один раз, після входу в кабінет. {клас} у тексті замінюється класом учня.
alter table public.announcements add column if not exists by_class boolean not null default false;
alter table public.announcements add column if not exists classes text[] not null default '{}';
alter table public.announcements add column if not exists coins integer not null default 0 check (coins between 0 and 1000);

-- окремо від переглядів: «Поп-ап знову» очищує перегляди, але вдруге забрати подарунок не можна
create table if not exists public.announcement_claims (
  student_id uuid not null references public.students on delete cascade,
  ann_id uuid not null references public.announcements on delete cascade,
  coins integer not null,
  claimed_at timestamptz not null default now(),
  primary key (student_id, ann_id)
);
alter table public.announcement_claims enable row level security;
revoke all on public.announcement_claims from anon, authenticated;

create or replace function public._ann_for(a public.announcements, s public.students) returns boolean
language sql stable
as $$ select not a.by_class or s.class_label = any (a.classes) or (s.test_account and 'ТЕСТ' = any (a.classes)) $$;

create or replace function public._ann_json(a public.announcements, p_full boolean) returns jsonb
language sql stable
as $$
  select jsonb_build_object('id', a.id, 'kind', a.kind, 'title', a.title, 'summary', a.summary,
    'emoji', a.emoji, 'color', a.color, 'cover', a.cover, 'link_url', a.link_url, 'cta', a.cta,
    'pinned', a.pinned, 'published_at', a.published_at, 'coins', a.coins)
    || case when p_full then jsonb_build_object('body', a.body) else '{}'::jsonb end
$$;

create or replace function public._ann_student(a public.announcements, s public.students, p_full boolean) returns jsonb
language sql stable security definer set search_path = public, extensions
as $$
  select replace(public._ann_json(a, p_full)::text, '{клас}', btrim(to_jsonb(s.class_label)::text, '"'))::jsonb
    || jsonb_build_object('seen', exists (select 1 from public.announcement_views v where v.ann_id = a.id and v.student_id = s.id),
         'claimed', exists (select 1 from public.announcement_claims c where c.ann_id = a.id and c.student_id = s.id))
$$;

-- подарунок показуємо при кожному вході, доки його не забрали; звичайні новини — один раз
create or replace function public.student_news(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students; pop jsonb;
begin
  s := public._student_from(p_token);
  select public._ann_student(a, s, true) into pop
    from public.announcements a
   where public._ann_live(a) and a.show_popup and public._ann_for(a, s)
     and case when a.coins > 0
         then not exists (select 1 from public.announcement_claims c where c.ann_id = a.id and c.student_id = s.id)
         else a.published_at > now() - interval '30 days'
          and not exists (select 1 from public.announcement_views v where v.ann_id = a.id and v.student_id = s.id) end
   order by (a.coins > 0) desc, a.published_at desc limit 1;
  return jsonb_build_object('popup', pop, 'list', coalesce((
    select jsonb_agg(t.x order by t.pinned desc, t.published_at desc)
      from (select public._ann_student(a, s, a.coins > 0) as x, a.pinned, a.published_at
              from public.announcements a where public._ann_live(a) and a.show_home and public._ann_for(a, s)
             order by a.pinned desc, a.published_at desc limit 8) t), '[]'::jsonb));
end $$;

create or replace function public.student_news_seen(p_token text, p_id uuid, p_opened boolean default false) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students;
begin
  s := public._student_from(p_token);
  if not exists (select 1 from public.announcements a where a.id = p_id and public._ann_live(a) and public._ann_for(a, s)) then return; end if;
  insert into public.announcement_views (student_id, ann_id, opened_at)
  values (s.id, p_id, case when p_opened then now() end)
  on conflict (student_id, ann_id) do update
    set opened_at = coalesce(public.announcement_views.opened_at, excluded.opened_at);
end $$;

create or replace function public.student_news_claim(p_token text, p_id uuid) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students; a public.announcements; n integer := 0; bal integer;
begin
  s := public._student_from(p_token);
  select * into a from public.announcements x where x.id = p_id;
  if not found or a.coins <= 0 or not public._ann_live(a) or not public._ann_for(a, s) then
    raise exception 'Цей подарунок уже недоступний.' using errcode = 'P0001';
  end if;
  insert into public.announcement_claims (student_id, ann_id, coins) values (s.id, a.id, a.coins) on conflict do nothing;
  if found then
    n := a.coins;
    perform public._award(s.id, 0, n, 'Подарунок: ' || replace(a.title, '{клас}', s.class_label), 'gift');
    perform public.student_news_seen(p_token, p_id, true);
  end if;
  select coins into bal from public.students where id = s.id;
  return jsonb_build_object('got', n, 'coins', bal);
end $$;

-- головна й сторінка новин: сповіщення для окремих класів там не показуємо
create or replace function public.news_public(p_limit integer default 6) returns jsonb
language sql stable security definer set search_path = public, extensions
as $$
  select coalesce(jsonb_agg(t.x order by t.pinned desc, t.published_at desc), '[]'::jsonb)
    from (select public._ann_json(a, false) as x, a.pinned, a.published_at
            from public.announcements a where public._ann_live(a) and a.show_home and not a.by_class
           order by a.pinned desc, a.published_at desc limit least(greatest(coalesce(p_limit, 6), 1), 20)) t
$$;

create or replace function public.news_get(p_id uuid) returns jsonb
language sql stable security definer set search_path = public, extensions
as $$
  select replace(public._ann_json(a, true)::text, '{клас}', '7 клас')::jsonb
    from public.announcements a where a.id = p_id and public._ann_live(a)
$$;

-- шапка сайту: чи чекає подарунок у кабінеті
create or replace function public.student_brief(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare s public.students; l integer;
begin
  s := public._student_from(p_token); l := public.level_of(s.xp);
  return jsonb_build_object('id', s.id, 'nickname', s.nickname, 'xp', s.xp, 'coins', s.coins, 'level', l,
    'level_from', public.level_floor(l), 'level_to', public.level_floor(l + 1), 'avatar', s.avatar,
    'level4', l >= 4 and s.level4_seen_at is null,
    'gifts', (select count(*) from public.student_badges sb where sb.student_id = s.id and sb.gift and sb.gift_seen_at is null),
    'gift_coins', (select coalesce(sum(a.coins), 0) from public.announcements a
      where a.coins > 0 and a.show_popup and public._ann_live(a) and public._ann_for(a, s)
        and not exists (select 1 from public.announcement_claims c where c.ann_id = a.id and c.student_id = s.id)));
end $$;

-- ---------- адмінка ----------
create or replace function public.admin_news(p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare total integer;
begin
  perform public._admin_from(p_token);
  select count(*) into total from public.students where not test_account and not blocked;
  return jsonb_build_object('students', total,
    'classes', coalesce((select jsonb_agg(c order by c) from (select distinct class_label c from public.students where not test_account and not blocked) q), '[]'::jsonb),
    'list', coalesce((
    select jsonb_agg(to_jsonb(a) || jsonb_build_object(
      'live', public._ann_live(a),
      'aud', (select count(*) from public.students st where not st.test_account and not st.blocked and (not a.by_class or st.class_label = any (a.classes))),
      'seen', (select count(*) from public.announcement_views v join public.students st on st.id = v.student_id
                where v.ann_id = a.id and not st.test_account),
      'opened', (select count(*) from public.announcement_views v join public.students st on st.id = v.student_id
                  where v.ann_id = a.id and v.opened_at is not null and not st.test_account),
      'by', case when a.by_class then (select jsonb_agg(jsonb_build_object('c', q.c, 'n', q.n, 'got', q.got) order by q.c) from (
              select st.class_label c, count(*) n,
                     count(*) filter (where case when a.coins > 0 then cl.student_id is not null else v.student_id is not null end) got
                from public.students st
                left join public.announcement_claims cl on cl.student_id = st.id and cl.ann_id = a.id
                left join public.announcement_views v on v.student_id = st.id and v.ann_id = a.id
               where not st.test_account and not st.blocked group by st.class_label) q) end,
      'claimed', (select count(*) from public.announcement_claims c join public.students st on st.id = c.student_id
                   where c.ann_id = a.id and not st.test_account))
      order by a.published_at desc nulls first, a.created_at desc)
    from public.announcements a), '[]'::jsonb));
end $$;

create or replace function public.admin_news_save(p_token text, p_id uuid, p jsonb) returns uuid
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare nid uuid := coalesce(p_id, gen_random_uuid()); cn integer := 0;
begin
  perform public._admin_from(p_token);
  if length(btrim(coalesce(p->>'title', ''))) < 2 then
    raise exception 'Вкажіть заголовок.' using errcode = 'P0001';
  end if;
  if octet_length(coalesce(p->>'cover', '')) > 400000 then
    raise exception 'Обкладинка завелика — оберіть менше зображення.' using errcode = 'P0001';
  end if;
  if coalesce(p->>'cover', '') <> '' and p->>'cover' !~ '^(data:image/(png|jpeg|webp);base64,|https://in4matika\.org\.ua/app/assets/news/[a-z0-9-]+\.webp$)' then
    raise exception 'Обкладинка має бути PNG, JPEG або WebP.' using errcode = 'P0001';
  end if;
  if coalesce(p->>'link_url', '') <> '' and p->>'link_url' !~ '^(https://|/|\./|\.\./)' then
    raise exception 'Посилання має починатися з https:// або /' using errcode = 'P0001';
  end if;
  if coalesce(p->>'coins', '') <> '' then
    if p->>'coins' !~ '^\d{1,4}$' or (p->>'coins')::integer > 1000 then
      raise exception 'Подарунок — від 0 до 1000 Байтсів.' using errcode = 'P0001';
    end if;
    cn := (p->>'coins')::integer;
  end if;
  insert into public.announcements as a (id, kind, title, summary, body, emoji, color, cover, link_url, cta,
                                         show_popup, show_home, pinned, expires_at, by_class, coins)
  values (nid, coalesce(nullif(p->>'kind', ''), 'drop'), btrim(p->>'title'), coalesce(btrim(p->>'summary'), ''),
          coalesce(p->>'body', ''), coalesce(nullif(btrim(p->>'emoji'), ''), '🚀'), coalesce(nullif(p->>'color', ''), 'blue'),
          nullif(p->>'cover', ''), nullif(btrim(p->>'link_url'), ''), coalesce(nullif(btrim(p->>'cta'), ''), 'Детальніше'),
          coalesce((p->>'show_popup')::boolean, true), coalesce((p->>'show_home')::boolean, true),
          coalesce((p->>'pinned')::boolean, false), nullif(p->>'expires_at', '')::timestamptz,
          coalesce((p->>'by_class')::boolean, false), cn)
  on conflict (id) do update set kind = excluded.kind, title = excluded.title, summary = excluded.summary,
    body = excluded.body, emoji = excluded.emoji, color = excluded.color, cover = excluded.cover,
    link_url = excluded.link_url, cta = excluded.cta, show_popup = excluded.show_popup,
    show_home = excluded.show_home, pinned = excluded.pinned, expires_at = excluded.expires_at, updated_at = now(),
    -- стара відкрита сторінка адмінки цих полів не надсилає: тоді лишаємо, як було
    by_class = case when p ? 'by_class' then excluded.by_class else a.by_class end,
    coins = case when p ? 'coins' then excluded.coins else a.coins end;
  return nid;
end $$;

create or replace function public.admin_news_publish(p_token text, p_id uuid, p_on boolean, p_again boolean default false) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  if p_on then
    if exists (select 1 from public.announcements where id = p_id and by_class and classes = '{}') then
      raise exception 'Це сповіщення надсилається окремо по класах: оберіть клас.' using errcode = 'P0001';
    end if;
    update public.announcements set published_at = case when p_again or published_at is null then now() else published_at end,
      updated_at = now() where id = p_id;
    if p_again then delete from public.announcement_views where ann_id = p_id; end if;
  else
    update public.announcements set published_at = null, classes = '{}', updated_at = now() where id = p_id;
  end if;
end $$;

-- надіслати одному класу; 'ТЕСТ' — лише тестовим акаунтам
create or replace function public.admin_news_send(p_token text, p_id uuid, p_class text) returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
begin
  perform public._admin_from(p_token);
  if p_class is distinct from 'ТЕСТ' and not exists (select 1 from public.students where class_label = p_class) then
    raise exception 'Такого класу немає.' using errcode = 'P0001';
  end if;
  update public.announcements set classes = case when p_class = any (classes) then classes else classes || p_class end,
    published_at = coalesce(published_at, now()), updated_at = now() where id = p_id and by_class;
  if not found then raise exception 'Сповіщення не знайдено.' using errcode = 'P0001'; end if;
end $$;

do $$
declare fn text;
begin
  foreach fn in array array['student_news_claim(text, uuid)', 'admin_news_send(text, uuid, text)'] loop
    execute 'revoke all on function public.' || fn || ' from public, anon, authenticated';
    execute 'grant execute on function public.' || fn || ' to anon, authenticated';
  end loop;
end $$;
revoke all on function public._ann_for(public.announcements, public.students) from public, anon, authenticated;
revoke all on function public._ann_student(public.announcements, public.students, boolean) from public, anon, authenticated;

-- чернетка новорічного подарунка для всіх: публікує вчитель з адмінки; картка на головній веде у вхід до кабінету
insert into public.announcements (id, kind, title, summary, body, emoji, color, cover, link_url, cta, by_class, coins)
values ('20270101-0000-4000-8000-000000000100', 'event', 'Ви круті. Це вам!', 'Новорічний подарунок від учителя: +100 Байтсів.',
E'Привіт, {клас}! Це ваш учитель інформатики.\n\nДякую вам за старт in4: за перший код, за ваші ідеї і навіть за баги, які ви знайшли. Ви круті, і робити це для вас справді цікаво.\n\nТримайте **+100 Байтсів** від мене. Відпочивайте, висипайтесь і гарно святкуйте. З Новим роком!',
'🎁', 'blue', 'https://in4matika.org.ua/app/assets/news/ny2027.webp', '/app/', 'Забрати', false, 100)
on conflict (id) do nothing;
