-- Етап 28: характеристика учня. Відкочується.
do $$
declare aid uuid; adm text; a uuid; ta text; r text := E'\n'; j jsonb;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token(); insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  a := ((public.admin_create_student(adm, 'Нотатка Тест', 'ЦІ'))->>'id')::uuid; ta := (public.student_login((public.admin_reset_code(adm, a))->>'code'))->>'token';
  set local role anon;
  j := public.admin_note_save(adm, a, array[' допитливість ', 'Лідерство', 'лідерство', ''], '7-9', ' коментар-таємниця ', '', 'спокій');
  r := r || '1 збережено, повтори прибрано, порядок: ' || (j->'tags' = '["допитливість", "Лідерство"]' and j->>'grade' = '7-9' and j->>'comment' = 'коментар-таємниця') || E'\n';
  r := r || '2 у списку вчителя: ' || (public.admin_notes(adm) @> jsonb_build_array(jsonb_build_object('student_id', a))) || E'\n';
  r := r || '3 учень у своєму кабінеті цього не бачить: ' || (public.student_me(ta)::text not like '%таємниця%' and public.leaderboard(ta)::text not like '%таємниця%') || E'\n';
  begin perform public.admin_notes(ta); r := r || '4 ПОМИЛКА: учень читає' || E'\n'; exception when others then r := r || '4 учень не читає: true' || E'\n'; end;
  begin perform public.admin_note_save(ta, a, array['x'], null, '', '', ''); r := r || '5 ПОМИЛКА: учень пише' || E'\n'; exception when others then r := r || '5 учень не пише: true' || E'\n'; end;
  begin perform public.admin_note_save(adm, a, null, '1-3', '', '', ''); r := r || '6 ПОМИЛКА: чужий діапазон' || E'\n'; exception when others then r := r || '6 чужий діапазон відхилено: true' || E'\n'; end;
  begin perform 1 from public.teacher_notes; r := r || '7 ПОМИЛКА: таблиця відкрита' || E'\n'; exception when others then r := r || '7 таблиця закрита: true' || E'\n'; end;
  r := r || '8 порожня характеристика видаляється: ' || (public.admin_note_save(adm, a, '{}', '', ' ', '', '') is null and not public.admin_notes(adm) @> jsonb_build_array(jsonb_build_object('student_id', a)));
  raise exception '%', r;
end $$;
