-- Дослідницька аналітика. Відкочується.
do $$
declare aid uuid; r text := E'\n'; adm text; t text; sid uuid; x jsonb; me jsonb; it jsonb;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token();
  insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  set local role anon;
  r := r || 'norm: ' || public._norm_class('7a') || '=' || public._norm_class('7А') || ' ' || public._norm_class(' 7-B ') || E'\n';
  sid := ((public.admin_create_student(adm, 'Дослід Учень', '7a'))->>'id')::uuid;
  t := (public.student_login((public.admin_reset_code(adm, sid))->>'code'))->>'token';
  perform public.admin_set_gender(adm, array[sid], 'f');
  perform public.student_ping(t, 'editor', 'code', 30, 'phone:iOS');
  perform public.student_events(t, '[{"type":"shop_open"},{"type":"item_seen","ref":"costume-king"},{"type":"item_want","ref":"costume-king"},{"type":"hack","ref":"x"}]', 'phone:iOS');
  perform public.student_task_save(t, 'pr17-1', 'print(1)', '{"typed":8,"ms":9000}');
  perform public.student_task_done(t, 'pr17-1', '{"len":8,"typed":8,"ms":9000,"runs":2}');
  x := public.admin_analytics(adm, current_date - 1, current_date + 1);
  me := (select e from jsonb_array_elements(x->'students') e where e->>'id' = sid::text);
  r := r || 'учень: gender=' || (me->>'gender') || ' phone=' || (me->>'sec_phone') || ' shop_opens=' || (me->>'shop_opens') || ' taps=' || (me->>'item_taps') || E'\n';
  r := r || 'завдання: ' || (me->'tasks')::text || E'\n';
  it := (select e from jsonb_array_elements(x->'shop') e where e->>'item' = 'costume-king');
  r := r || 'магазин king: ' || it::text || E'\n';
  r := r || 'пристрої: ' || (x->'devices')::text || ' слотів=' || jsonb_array_length(x->'slots') || E'\n';
  raise exception 'ЕТАП 11 (скасовано):%', r;
end $$;
