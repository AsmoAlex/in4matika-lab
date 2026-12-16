-- Приховані учні. Відкочується.
do $$
declare aid uuid; r text := E'\n'; adm text; t text; t2 text; sid uuid; sid2 uuid; me jsonb; n0 int; n1 int;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token();
  insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  set local role anon;
  sid := ((public.admin_create_student(adm, 'Схований', '7'))->>'id')::uuid;
  t := (public.student_login((public.admin_reset_code(adm, sid))->>'code'))->>'token';
  perform public.student_set_nickname(t, 'HideMe');
  perform public.admin_award(adm, array[sid], 99999, 0, 'тест');
  n0 := jsonb_array_length(public.leaderboard(t));
  r := r || 'до: перший=' || (public.leaderboard(t) -> 0 ->> 'nickname') || ' rank=' || coalesce(public.student_me(t)->>'rank', 'null') || E'\n';
  perform public.admin_set_hidden(adm, sid, true);
  n1 := jsonb_array_length(public.leaderboard(t));
  r := r || 'після: у рейтингу ' || n0 || '→' || n1 || ', перший=' || coalesce(public.leaderboard(t) -> 0 ->> 'nickname', '-') || ' rank=' || coalesce(public.student_me(t)->>'rank', 'null') || E'\n';
  r := r || 'в адмінці hidden=' || (select e->>'hidden' from jsonb_array_elements(public.admin_overview(adm)->'students') e where e->>'id' = sid::text) || E'\n';
  begin perform public.admin_set_hidden(t, sid, false); r := r || E'ПОМИЛКА: учень сам себе відкрив\n';
  exception when others then r := r || 'учень → приховування: ' || sqlerrm || E'\n'; end;
  raise exception 'ЕТАП 5 (скасовано):%', r;
end $$;
-- Wed Dec 16 17:32:45 EET 2026
