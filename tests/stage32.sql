-- Етап 32: нагорода за боса. Відкочується (урок відкривається лише всередині тесту).
do $$
declare aid uuid; adm text; a uuid; b uuid; ta text; tb text; r text := E'\n'; j jsonb; x0 int; c0 int; r1 uuid := gen_random_uuid(); wasopen boolean; bid text;
begin
  select open into wasopen from public.lessons where id = 'boss1';
  select badge_id into bid from public.games where id = 'boss-crab';
  r := r || '0 бос зараз відкритий: ' || wasopen || ', бейдж: ' || bid || ', перемог у базі: ' || (select count(*) from public.boss_wins) || E'\n';
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token(); insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  a := ((public.admin_create_student(adm, 'Бос Тест', 'ЦІ'))->>'id')::uuid; ta := (public.student_login((public.admin_reset_code(adm, a))->>'code'))->>'token';
  b := ((public.admin_create_student(adm, 'Бос Інший', 'ЦІ'))->>'id')::uuid; tb := (public.student_login((public.admin_reset_code(adm, b))->>'code'))->>'token';
  select xp, coins into x0, c0 from public.students where id = a;
  perform public.admin_set_lesson(adm, 'boss1', false); set local role anon;
  begin perform public.student_boss_win(ta, 'boss-crab', r1, 5, 20, 20, 0, 300); r := r || E'1 ПОМИЛКА: закритий урок дав нагороду\n'; exception when others then r := r || '1 закрито: ' || sqlerrm || E'\n'; end;
  perform public.admin_set_lesson(adm, 'boss1', true);
  begin perform public.student_boss_win(ta, 'boss-crab', r1, 5, 19, 20, 0, 300); r := r || E'2 ПОМИЛКА: замало влучань\n'; exception when others then r := r || E'2 замало влучань: відхилено\n'; end;
  begin perform public.student_boss_win(ta, 'boss-crab', r1, 6, 20, 20, 0, 300); r := r || E'2 ПОМИЛКА: зайві серця\n'; exception when others then r := r || E'2 зайві серця: відхилено\n'; end;
  begin perform 1 from public.boss_wins; r := r || E'3 ПОМИЛКА: таблицю видно\n'; exception when others then r := r || E'3 таблиця закрита\n'; end;
  j := public.student_boss(ta, 'boss-crab'); r := r || '4 рекорду ще немає: ' || (j->'best' = 'null'::jsonb and (j->>'open')::boolean) || E'\n';
  j := public.student_boss_win(ta, 'boss-crab', r1, 1, 20, 60, 2, 900);
  r := r || '5 найслабша перемога +200/+100, бейдж: ' || (j->>'xp' = '200' and j->>'coins' = '100' and (j->>'first')::boolean and j->'me'->'badges' @> jsonb_build_array(jsonb_build_object('id', bid))) || E'\n';
  j := public.student_boss_win(ta, 'boss-crab', r1, 1, 20, 60, 2, 900);
  r := r || '6 той самий бій удруге показує те саме: ' || (j->>'xp' = '200' and j->'best'->>'wins' = '1') || E'\n';
  j := public.student_boss_win(ta, 'boss-crab', gen_random_uuid(), 3, 20, 24, 0, 600);
  r := r || '7 краще: результат ' || (j->>'score_xp') || '/' || (j->>'score_coins') || ', доплата +' || (j->>'xp') || '/+' || (j->>'coins') || E'\n';
  j := public.student_boss_win(ta, 'boss-crab', gen_random_uuid(), 2, 20, 30, 0, 600);
  r := r || '8 гірше — без доплати: ' || (j->>'xp' = '0' and j->>'coins' = '0' and not (j->>'first')::boolean) || E'\n';
  j := public.student_boss_win(ta, 'boss-crab', gen_random_uuid(), 5, 20, 20, 0, 400);
  j := public.student_boss_win(ta, 'boss-crab', gen_random_uuid(), 5, 20, 20, 0, 400);
  r := r || '9 рекорд 300/150, далі нуль: ' || (j->>'xp' = '0' and j->'best'->>'xp' = '300' and j->'best'->>'coins' = '150') || E'\n';
  begin perform public.student_boss_win(tb, 'boss-crab', r1, 5, 20, 20, 0, 300); r := r || E'10 ПОМИЛКА: чужий бій\n'; exception when others then r := r || E'10 чужий бій: відхилено\n'; end;
  reset role;
  r := r || (select '11 разом рівно +300 XP і +150 Байтсів: ' || (xp - x0 = 300 and coins - c0 = 150) from public.students where id = a) || E'\n';
  r := r || '12 журнал сходиться: ' || (select sum(d_xp) = 300 and sum(d_coins) = 150 from public.ledger where student_id = a and source = 'game') || E'\n';
  r := r || '13 в аналітиці: ' || (select count(*) from jsonb_array_elements(public.admin_items(adm)->'items') i where i->>'id' = 'boss-crab') || ', зірки ' || (select stars || ', боїв ' || plays from public.game_results where student_id = a and game_id = 'boss-crab');
  raise exception '%', r;
end $$;
