-- Етап 33: 4 рівень і урок 4. Відкочується.
do $$
declare aid uuid; adm text; a uuid; ta text; r text := E'\n'; j jsonb; k text;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token(); insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  a := ((public.admin_create_student(adm, 'Рівень Тест', 'ЦІ'))->>'id')::uuid; ta := (public.student_login((public.admin_reset_code(adm, a))->>'code'))->>'token';
  r := r || '1 вище 4 рівня нічого немає: ' || (not exists (select 1 from public.items where min_level > 4) and not exists (select 1 from public.emotion_drops where min_level > 4)
     and (select max(public._color_level(c)) from unnest(array['teal','yellow','sky','violet','mint']) c) = 4
     and (select max(public._emotion_level(e)) from unnest(array['dizzy','rich','confused','wink','cry','cool']) e) = 4) || E'\n';
  update public.students set xp = 599 where id = a;
  set local role anon;
  j := public.student_brief(ta); r := r || '2 на 599 XP вікна немає: ' || (j->>'level' = '3' and not (j->>'level4')::boolean) || E'\n';
  perform public.student_level4_seen(ta);
  reset role; update public.students set xp = 600 where id = a; set local role anon;
  j := public.student_brief(ta); r := r || '3 на 600 XP вікно чекає (передчасна позначка не рахується): ' || (j->>'level' = '4' and (j->>'level4')::boolean) || E'\n';
  perform public.student_set_avatar(ta, 'mint', 'violet', 'sky', 'cool', null); r := r || E'4 усі кольори й емоції зберігаються\n';
  perform public.student_level4_seen(ta); j := public.student_brief(ta); r := r || '5 вдруге не показуємо: ' || (not (j->>'level4')::boolean) || E'\n';
  begin perform public.student_game(ta, 'g3-pizza', 3, 0); r := r || E'6 ПОМИЛКА: піцерія ще є\n'; exception when others then r := r || '6 піцерія: ' || sqlerrm || E'\n'; end;
  perform public.admin_set_lesson(adm, 'urok3', true);
  j := public.student_game(ta, 'g3-quiz', 2, 0); r := r || '7 квіз +25 XP і +10 Байтсів: ' || (j->>'xp' = '25' and j->>'coins' = '10') || E'\n';
  j := public.student_games(ta, 'urok3'); r := r || '8 ігри уроку: ' || (select string_agg(g->>'id', ', ') from jsonb_array_elements(j->'games') g) || E'\n';
  reset role; raise exception '%', r;
end $$;
