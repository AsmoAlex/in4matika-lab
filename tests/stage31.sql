-- Етап 31: чат. Відкочується. Справжніх повідомлень у журнал не виводимо.
do $$
declare aid uuid; adm text; a uuid; b uuid; ta text; tb text; r text := E'\n'; j jsonb; k jsonb; c uuid; m bigint; i integer;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token(); insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  a := ((public.admin_create_student(adm, 'Чат Тест', 'ЦІ'))->>'id')::uuid; ta := (public.student_login((public.admin_reset_code(adm, a))->>'code'))->>'token';
  b := ((public.admin_create_student(adm, 'Інший Чат', 'ЦІ'))->>'id')::uuid; tb := (public.student_login((public.admin_reset_code(adm, b))->>'code'))->>'token';
  set local role anon;
  r := r || '1 без повідомлення вчителя чату немає: ' || (public.student_chat(ta) is null) || E'\n';
  begin perform public.student_chat_send(ta, gen_random_uuid(), 'я перший'); r := r || E'2 ПОМИЛКА: учень почав сам\n'; exception when others then r := r || E'2 учень не може почати: true\n'; end;
  perform public.admin_chat_send(adm, a, ' Привіт '); perform public.admin_chat_send(adm, a, 'Як справи?');
  j := public.student_chat(ta); c := (j->>'chat')::uuid; m := (j->'messages'->1->>'id')::bigint;
  r := r || '3 один чат, два нових: ' || (j->>'unread' = '2' and jsonb_array_length(j->'messages') = 2 and j->'messages'->0->>'body' = 'Привіт') || E'\n';
  r := r || '4 інший учень не бачить: ' || (public.student_chat(tb) is null and public.student_chat(tb, c) is null) || E'\n';
  begin perform public.student_chat_send(tb, c, 'чуже'); r := r || E'5 ПОМИЛКА: пише в чужий чат\n'; exception when others then r := r || E'5 у чужий чат не пише: true\n'; end;
  j := public.student_chat(ta, c, m, true);
  r := r || '6 прочитано, старе не повторюється: ' || (j->>'unread' = '0' and j->'messages' = '[]') || E'\n';
  perform public.student_chat_send(ta, c, 'Добре');
  select x into k from jsonb_array_elements(public.admin_chats(adm)) x where x->>'id' = a::text;
  r := r || '7 вчитель бачить відповідь: ' || (k->>'unread' = '1' and k->>'last' = 'Добре') || E'\n';
  k := public.admin_chat(adm, a);
  r := r || '8 переписка: ' || (jsonb_array_length(k->'messages') = 3 and (k->'messages'->0->>'seen')::boolean and (k->>'open')::boolean) || E'\n';
  i := 0; begin loop perform public.student_chat_send(ta, c, 'x'); i := i + 1; exit when i > 20; end loop; exception when others then null; end;
  begin perform public.student_chat_send(ta, c, repeat('x', 900)); exception when others then r := r || 'ПОМИЛКА обмеження: ' || sqlerrm || E'\n'; end;
  r := r || '9 довге обрізано до 500: ' || (select max(length(x->>'body')) = 500 from jsonb_array_elements(public.admin_chat(adm, a)->'messages') x) || ', обмеження частоти: ' || (i = 9) || E'\n';
  perform public.admin_chat_close(adm, a);
  begin perform public.student_chat_send(ta, c, 'ще'); r := r || E'10 ПОМИЛКА: пише в закритий\n'; exception when others then r := r || '10 закрито для учня: ' || (public.student_chat(ta) is null) || E'\n'; end;
  perform public.admin_chat_send(adm, a, 'Нова розмова'); j := public.student_chat(ta, c, m);
  r := r || '11 нова розмова без старої: ' || (jsonb_array_length(j->'messages') = 1 and (j->>'chat')::uuid <> c and not exists (select 1 from jsonb_array_elements(public.admin_chat(adm, a)->'messages') x where x->>'body' = 'Привіт') = false) || E'\n';
  begin perform public.admin_chats(ta); r := r || E'12 ПОМИЛКА: учень в адмінці\n'; exception when others then r := r || E'12 учень не читає чати вчителя: true\n'; end;
  begin perform 1 from public.chat_messages; r := r || E'13 ПОМИЛКА: таблиця відкрита\n'; exception when others then r := r || E'13 таблиця закрита: true\n'; end;
  raise exception '%', r;
end $$;
