-- Етап 20: нагороди лабораторії. Відкочується (урок відкривається лише всередині тесту). Запускати після міграції stage20.
do $$
declare aid uuid; adm text; sid uuid; t text; x jsonb; r text := E'\n'; i int; x0 int; c0 int; g text; wasopen boolean;
begin
  select open into wasopen from public.lessons where id = 'lab1'; r := r || 'лабораторія зараз відкрита: ' || wasopen || E'\n';
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token();
  insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  sid := ((public.admin_create_student(adm, 'Лаб Тест', '7А'))->>'id')::uuid;
  t := (public.student_login((public.admin_reset_code(adm, sid))->>'code'))->>'token';
  select xp, coins into x0, c0 from public.students where id = sid;
  perform public.admin_set_lesson(adm, 'lab1', false); set local role anon;
  begin perform public.student_prize(t, 'claw-1'); r := r || E'ПОМИЛКА: закритий урок дав приз\n'; exception when others then r := r || 'закрито: ' || sqlerrm || E'\n'; end;
  begin perform public.student_game(t, 'lab-santa', 3, 1); r := r || E'ПОМИЛКА: закритий урок дав нагороду\n'; exception when others then r := r || 'закрито: ' || sqlerrm || E'\n'; end;
  begin perform 1 from public.student_prizes; r := r || E'ПОМИЛКА: таблицю призів видно\n'; exception when others then r := r || E'таблиця призів закрита\n'; end;
  perform public.admin_set_lesson(adm, 'lab1', true);
  foreach g in array array['lab-santa', 'lab-bird', 'lab-catch', 'lab-claw'] loop perform public.student_game(t, g, 3, 1); end loop;
  for i in 1..7 loop x := public.student_prize(t, 'claw-' || i); end loop;
  r := r || 'бейдж після 7 призів: ' || (x->>'badge_won') || E'\n';
  x := public.student_prize(t, 'claw-1'); r := r || 'повторно claw-1: +' || (x->>'xp') || ' XP' || E'\n';
  x := public.student_prize(t, 'claw-8'); r := r || 'бейдж після 8-го: ' || (x->>'badge_won') || E'\n';
  x := public.student_prize(t, 'claw-8'); r := r || 'бейдж удруге: ' || (x->>'badge_won') || E'\n';
  x := public.student_lab(t); r := r || 'стан: ' || (x->'badge'->>'name') || ', є=' || (x->>'has_badge') || ', призів=' || jsonb_array_length(x->'prizes') || ', зірки=' || (x->'stars')::text || E'\n';
  reset role;
  r := r || (select 'разом: +' || (xp - x0) || ' XP, +' || (coins - c0) || ' Байтсів' from public.students where id = sid);
  raise exception '%', r;
end $$;
