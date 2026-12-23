-- Етап 21: перевірка «набрано вручну». Відкочується. Запускати після міграції stage21.
do $$
declare aid uuid; adm text; sid uuid; t text; x jsonb; r text := E'\n'; k text; ids text[]; i int := 0; s jsonb;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token(); insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  select array_agg(id order by sort) into ids from public.tasks where lesson = 'pr17' and active;
  foreach s in array array['{"len":89,"typed":341,"pastes":1,"ms":908803,"runs":30}', '{"len":89,"typed":6,"pastes":1,"ms":908803,"runs":1}', '{"len":89,"typed":95,"pastes":0,"ms":900,"runs":1}', '{"len":89,"typed":60,"pastes":2,"ms":90000,"runs":1}']::jsonb[] loop
    i := i + 1; sid := ((public.admin_create_student(adm, 'Набір Тест ' || i, '7А'))->>'id')::uuid; t := (public.student_login((public.admin_reset_code(adm, sid))->>'code'))->>'token';
    begin x := public.student_task_done(t, ids[1], s); r := r || i || ': зараховано ' || (x->>'awarded') || E'\n'; exception when others then r := r || i || ': ' || sqlerrm || E'\n'; end;
  end loop;
  raise exception '%', r;
end $$;
