-- Конструктор бейджів і сповіщення. Відкочується.
do $$
declare aid uuid; r text := E'\n'; adm text; t text; sid uuid; x jsonb; bid text; nid uuid; v text;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token();
  insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  set local role anon;
  sid := ((public.admin_create_student(adm, 'Новини Тест', '7А'))->>'id')::uuid;
  t := (public.student_login((public.admin_reset_code(adm, sid))->>'code'))->>'token';

  -- бейдж з конструктора
  bid := public.admin_save_badge_v2(adm, null, 'Тест-конструктор', '⭐', 'опис', 'blue',
    '{"shape":"star","c1":"#3a5ff0","content":"emoji","emoji":"⭐","label":"ТЕСТ"}'::jsonb);
  x := public.badge_designs(null); v := x->>'ver';
  r := r || 'дизайн є: ' || (x->'designs' ? bid)::text || ' art=' || coalesce((select e->>'art' from jsonb_array_elements(public.admin_overview(adm)->'badges') e where e->>'id' = bid), 'null') || E'\n';
  r := r || 'та сама версія без даних: ' || (not (public.badge_designs(v) ? 'designs'))::text || E'\n';
  begin perform public.admin_save_badge_v2(adm, bid, 'Тест', '⭐', '', 'blue', '{"img":"javascript:alert(1)"}'::jsonb);
    r := r || E'ПОМИЛКА: прийняв погане зображення\n';
  exception when others then r := r || 'погане зображення: ' || sqlerrm || E'\n'; end;
  perform public.admin_save_badge_v2(adm, bid, 'Тест', '⭐', '', 'blue', null);
  r := r || 'без дизайну art=' || coalesce((select e->>'art' from jsonb_array_elements(public.admin_overview(adm)->'badges') e where e->>'id' = bid), 'null') || E'\n';

  -- сповіщення
  nid := public.admin_news_save(adm, null, '{"title":"Новий дроп","summary":"Костюми й бейджі","body":"## Що нового\nКупа всього","kind":"drop"}'::jsonb);
  x := public.student_news(t);
  r := r || 'чернетка прихована: ' || (x->'popup' = 'null'::jsonb or x->>'popup' is null)::text || E'\n';
  perform public.admin_news_publish(adm, nid, true);
  x := public.student_news(t);
  r := r || 'поп-ап після публікації: ' || coalesce(x->'popup'->>'title', 'немає') || ' стрічка=' || jsonb_array_length(x->'list') || E'\n';
  perform public.student_news_seen(t, nid, true);
  x := public.student_news(t);
  r := r || 'після перегляду поп-ап: ' || coalesce(x->'popup'->>'title', 'немає') || E'\n';
  r := r || 'публічно: ' || jsonb_array_length(public.news_public(6)) || ' / сторінка: ' || coalesce(public.news_get(nid)->>'title', 'немає') || E'\n';
  x := public.admin_news(adm);
  r := r || 'статистика: ' || ((x->'list')->0->>'seen') || ' бачили, ' || ((x->'list')->0->>'opened') || E' відкрили\n';
  perform public.admin_news_publish(adm, nid, true, true);
  r := r || 'показати знову: ' || coalesce(public.student_news(t)->'popup'->>'title', 'немає') || E'\n';
  perform public.admin_news_publish(adm, nid, false);
  r := r || 'знято: публічно ' || jsonb_array_length(public.news_public(6)) || E'\n';
  begin perform public.admin_news(t); r := r || E'ПОМИЛКА: учень відкрив адмінку новин\n';
  exception when others then r := r || 'учень → адмінка: ' || sqlerrm || E'\n'; end;
  raise exception 'ЕТАП 15 (скасовано):%', r;
end $$;
