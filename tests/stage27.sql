-- Етап 27: «Наживо». Відкочується.
do $$
declare aid uuid; adm text; a uuid; b uuid; c uuid; ta text; tb text; tc text; r text := E'\n'; j jsonb; x jsonb; t0 timestamptz; it text;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token(); insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  a := ((public.admin_create_student(adm, 'Наживо Перший', 'ЦІ'))->>'id')::uuid; ta := (public.student_login((public.admin_reset_code(adm, a))->>'code'))->>'token';
  b := ((public.admin_create_student(adm, 'Наживо Другий', 'ЦІ'))->>'id')::uuid; tb := (public.student_login((public.admin_reset_code(adm, b))->>'code'))->>'token';
  c := ((public.admin_create_student(adm, 'Наживо Службовий', 'ЦІ'))->>'id')::uuid; tc := (public.student_login((public.admin_reset_code(adm, c))->>'code'))->>'token';
  update public.students set test_account = true where id = c;
  perform public.student_ping(ta, 'practice', 'pr17', 30, 'desktop:Windows'); perform public.student_ping(tb, 'editor', 'code', 30, 'phone:iOS'); perform public.student_ping(tc, 'editor', 'code', 30, '');
  update public.activity set at = now() - interval '2 hours' where student_id = b;
  perform public.student_task_save(ta, 'pr17-1', 'print("привіт")', '{"typed":8,"ms":60000,"runs":4}');
  perform public.student_events(ta, '[{"type":"shop_open","ref":""}]');
  j := public.admin_live(adm, 'ЦІ');
  r := r || '1 двоє, тестового немає: ' || (jsonb_array_length(j->'students') = 2) || E'\n';
  r := r || '2 перший онлайн, другий ні: ' || ((j->'students'->0->>'online')::boolean and j->'students'->0->>'id' = a::text and not (j->'students'->1->>'online')::boolean) || E'\n';
  x := j->'students'->0->'acts';
  r := r || '3 дії: сторінка ' || (x @> '[{"t":"page","x":"pr17"}]') || ', код ' || (x @> '[{"t":"code","n":4}]') || ', магазин ' || (x @> '[{"t":"shop_open"}]') || ', код у списку не видно: ' || (j::text not like '%привіт%') || E'\n';
  j := public.admin_live(adm, null, a);
  r := r || '4 один учень із кодом: ' || (jsonb_array_length(j->'students') = 1 and j->'students'->0->'code'->>'code' = 'print("привіт")') || E'\n';
  begin perform public.admin_live(ta); r := r || '5 ПОМИЛКА: учень бачить' || E'\n'; exception when others then r := r || '5 учень не бачить: true' || E'\n'; end;
  t0 := clock_timestamp(); j := public.admin_live(adm); r := r || '6 усі класи: учнів ' || jsonb_array_length(j->'students') || ', мс ' || round(extract(epoch from clock_timestamp() - t0) * 1000) || ', байтів ' || length(j::text);
  raise exception '%', r;
end $$;
