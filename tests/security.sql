-- Безпека: учень не має доступу до адмінки, службових функцій і таблиць. Відкочується.
do $$
declare aid uuid; r text := E'\n'; adm text; t1 text; s1 uuid; n int;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token();
  insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  set local role anon;
  s1 := ((public.admin_create_student(adm, 'Тест Безпеки', '7'))->>'id')::uuid;
  perform public.admin_update_student(adm, s1, null, null, null, true);
  begin perform public.student_login((public.admin_reset_code(adm, s1))->>'code'); r := r || E'ПОМИЛКА: заблокований увійшов\n';
  exception when others then r := r || 'вхід заблокованого: ' || sqlerrm || E'\n'; end;
  perform public.admin_update_student(adm, s1, null, null, null, false);
  t1 := (public.student_login((public.admin_reset_code(adm, s1))->>'code'))->>'token';
  begin perform public.admin_overview(t1); r := r || E'ПОМИЛКА: учень відкрив адмінку\n';
  exception when others then r := r || 'учень → адмінка: ' || sqlerrm || E'\n'; end;
  begin perform public.admin_award(t1, array[s1], 999, 999, 'хак'); r := r || E'ПОМИЛКА: учень нарахував собі\n';
  exception when others then r := r || 'учень → нагорода собі: ' || sqlerrm || E'\n'; end;
  begin perform public._award(s1, 1000, 1000, 'хак', 'admin'); r := r || E'ПОМИЛКА: службова функція доступна\n';
  exception when others then r := r || '_award для anon: ' || sqlerrm || E'\n'; end;
  begin select count(*) into n from public.students; r := r || 'students напряму: ' || n || E' рядків\n';
  exception when others then r := r || 'students напряму: ' || sqlerrm || E'\n'; end;
  begin select count(*) into n from public.sessions; r := r || 'sessions напряму: ' || n || E' рядків\n';
  exception when others then r := r || 'sessions напряму: ' || sqlerrm || E'\n'; end;
  begin select count(*) into n from public.admins; r := r || 'admins напряму: ' || n || E' рядків\n';
  exception when others then r := r || 'admins напряму: ' || sqlerrm || E'\n'; end;
  raise exception 'БЕЗПЕКА (скасовано):%', r;
end $$;
