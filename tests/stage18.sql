-- Етап 18: пропозиції (ліміт, разова нагорода, фото), рейтинг з Байтсами, меню уроків, динаміка. Відкочується.
do $$
declare aid uuid; adm text; sid uuid; t text; x jsonb; r text := E'\n'; img text := 'data:image/png;base64,iVBORw0KGgo='; gid uuid;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token();
  insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  set local role anon;
  sid := ((public.admin_create_student(adm, 'Ідея Тест', '7А'))->>'id')::uuid;
  t := (public.student_login((public.admin_reset_code(adm, sid))->>'code'))->>'token';
  perform public.student_set_nickname(t, 'ideatest18');
  x := public.student_brief(t); r := r || 'шапка: рівень=' || (x->>'level') || ' Б=' || (x->>'coins') || E'\n';
  x := public.student_idea_send(t, 'costume', 'Хочу костюм дракона', jsonb_build_array(img, img)); gid := (x->>'id')::uuid;
  r := r || '1-ша: +' || (x->>'xp') || ' XP +' || (x->>'coins') || ' Б, лишилось ' || (x->>'left') || E'\n';
  x := public.student_idea_send(t, 'zzz', 'Друга ідея'); r := r || '2-га: +' || (x->>'xp') || ' XP, лишилось ' || (x->>'left') || E'\n';
  begin perform public.student_idea_send(t, 'bg', 'Фото з кодом', '["data:image/svg+xml;base64,AAAA"]'); r := r || E'ПОМИЛКА: svg прийнято\n';
  exception when others then r := r || 'svg: ' || sqlerrm || E'\n'; end;
  perform public.student_idea_send(t, 'bug', 'Третя ідея');
  begin perform public.student_idea_send(t, 'bug', 'Четверта ідея'); r := r || E'ПОМИЛКА: 4-ту прийнято\n';
  exception when others then r := r || '4-та: ' || sqlerrm || E'\n'; end;
  r := r || 'фото: ' || jsonb_array_length(public.admin_idea_images(adm, gid)) || ', у скриньці ≥3: ' || (public.admin_ideas_new(adm) >= 3) || E'\n';
  perform public.admin_idea_set(adm, gid, 'plan');
  r := r || 'статус: ' || (select e->>'status' from jsonb_array_elements(public.student_ideas(t)->'list') e where e->>'id' = gid::text) || E'\n';
  begin perform public.admin_ideas(t); r := r || E'ПОМИЛКА: учень бачить скриньку\n';
  exception when others then r := r || 'учень → скринька: ' || sqlerrm || E'\n'; end;
  begin perform public.admin_export_raw(t); r := r || E'ПОМИЛКА: учень отримав експорт\n';
  exception when others then r := r || 'учень → експорт: ' || sqlerrm || E'\n'; end;
  r := r || 'рейтинг з Байтсами: ' || (select e->>'coins' from jsonb_array_elements(public.leaderboard(t)) e where (e->>'me')::boolean) || E'\n';
  perform public.student_events(t, (select jsonb_build_array(jsonb_build_object('type', 'item_seen', 'ref', e->>'id'), jsonb_build_object('type', 'item_tap', 'ref', e->>'id')) from jsonb_array_elements(public.shop_list(t)) e limit 1));
  x := public.admin_insights(adm);
  r := r || 'перегляд товару: ' || coalesce((select (e->>'seen') || '/' || (e->>'taps') from jsonb_array_elements(x->'views') e where e->>'sid' = sid::text), '—') || E'\n';
  r := r || 'днів у динаміці: ' || (select count(*) from jsonb_array_elements(x->'days') e where e->>'sid' = sid::text) || E'\n';
  x := public.admin_export_raw(adm); r := r || 'експорт без імен: ' || (x::text not like '%Ідея Тест%') || E'\n';
  r := r || 'лабораторія: ' || (select e->>'kind' || ' ' || (e->>'open') from jsonb_array_elements(public.lessons_state()) e where e->>'id' = 'lab1') || E'\n';
  raise exception 'ЕТАП 18 (скасовано):%', r;
end $$;
-- перевірено після міграції 18
