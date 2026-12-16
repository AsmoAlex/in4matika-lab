-- Повний сценарій етапу 1. Усе виконується в одній транзакції і
-- наприкінці навмисно скасовується (raise exception) — у базі нічого не лишається.
do $$
declare
  aid uuid;
  r text := E'\n';
  adm text; c1 jsonb; c2 jsonb; t1 text; me jsonb; ov jsonb; lb jsonb; n int; s1 uuid; s2 uuid; x jsonb;
  ok boolean;
begin

  r := r || 'ping: ' || public.ping() || E'\n';
  r := r || 'admin_exists: ' || public.admin_exists() || E'\n';

  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token();
  insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  set local role anon;
  begin perform public.admin_setup('x', 'yyyyyyyyy'); r := r || E'ПОМИЛКА: другий admin_setup пройшов\n';
  exception when others then r := r || 'другий admin_setup заблоковано: ' || sqlerrm || E'\n'; end;
  begin perform public.admin_login('nobody', 'wrong'); r := r || E'ПОМИЛКА: невірний пароль прийнято\n';
  exception when others then r := r || 'невірний пароль: ' || sqlerrm || E'\n'; end;

  c1 := public.admin_create_student(adm, 'Олена Тест', '7-А');
  c2 := public.admin_create_student(adm, 'Максим Тест', '7-А');
  s1 := (c1->>'id')::uuid; s2 := (c2->>'id')::uuid;
  r := r || 'коди: ' || (c1->>'code') || ', ' || (c2->>'code') || E'\n';

  begin perform public.student_login('IN4-AAAA-AAAA'); r := r || E'ПОМИЛКА: чужий код прийнято\n';
  exception when others then r := r || 'невірний код: ' || sqlerrm || E'\n'; end;

  x := public.student_login(lower(replace(c1->>'code', '-', ' ')));  -- маленькі літери й пробіли теж працюють
  t1 := x->>'token';
  r := r || 'student_login: first=' || (x->>'first') || E'\n';
  me := public.student_me(t1);
  r := r || 'кабінет: xp=' || (me->>'xp') || ' coins=' || (me->>'coins') || ' level=' || (me->>'level')
          || ' бейджів=' || jsonb_array_length(me->'badges') || ' історія=' || jsonb_array_length(me->'history') || E'\n';

  begin perform public.student_set_nickname(t1, 'ab'); r := r || E'ПОМИЛКА: короткий нік прийнято\n';
  exception when others then r := r || 'короткий нік: ' || sqlerrm || E'\n'; end;
  me := public.student_set_nickname(t1, 'Байт_7');
  r := r || 'нікнейм: ' || (me->>'nickname') || E'\n';
  begin perform public.student_set_nickname(t1, 'Інший'); r := r || E'ПОМИЛКА: нік змінено вдруге\n';
  exception when others then r := r || 'повторна зміна ніку: ' || sqlerrm || E'\n'; end;

  n := public.admin_award(adm, array[s1, s2], 120, 30, 'Активність на уроці');
  r := r || 'нагорода двом учням: ' || n || E'\n';
  n := public.admin_award(adm, array[s1], 0, -1000, 'Штраф');
  me := public.student_me(t1);
  r := r || 'після штрафу -1000: coins=' || (me->>'coins') || ' (не нижче нуля) xp=' || (me->>'xp') || ' level=' || (me->>'level')
          || ' межі рівня ' || (me->>'level_from') || '..' || (me->>'level_to') || E'\n';

  n := public.admin_give_badge(adm, array[s1, s2], 'helper', 'Пояснив сусіду цикл');
  r := r || 'бейдж двом: ' || n || E'\n';
  n := public.admin_give_badge(adm, array[s1], 'helper', 'ще раз');
  r := r || 'повторний бейдж: ' || n || E' (має бути 0)\n';

  perform public.admin_update_student(adm, s2, null, null, 'Максік', false);
  lb := public.leaderboard(t1);
  r := r || 'рейтинг: ' || (select string_agg((e->>'nickname') || ' L' || (e->>'level') || case when (e->>'me')::boolean then ' (я)' else '' end, ', ')
                              from jsonb_array_elements(lb) e) || E'\n';
  r := r || 'у рейтингу немає справжніх імен: ' || (not (lb::text like '%Тест%')) || E'\n';

  ov := public.admin_overview(adm);
  r := r || 'адмінка: учнів=' || jsonb_array_length(ov->'students') || ' бейджів=' || jsonb_array_length(ov->'badges') || E'\n';
  r := r || 'журнал: ' || jsonb_array_length(public.admin_ledger(adm, null)) || ' записів; учня 1: '
          || jsonb_array_length(public.admin_ledger(adm, s1)) || E'\n';

  perform public.admin_save_badge(adm, null, 'Тестовий', '🧪', 'опис', 'gold');
  perform public.admin_update_student(adm, s1, null, null, 'Байт_7', true);
  begin perform public.student_me(t1); r := r || E'ПОМИЛКА: заблокований зайшов\n';
  exception when others then r := r || 'блокування: ' || sqlerrm || E'\n'; end;

  x := public.admin_reset_code(adm, s2);
  r := r || 'новий код: ' || (x->>'code') || E'\n';
  perform public.admin_delete_student(adm, s2);
  r := r || 'після видалення учнів: ' || jsonb_array_length((public.admin_overview(adm))->'students') || E'\n';

  begin perform public.admin_overview(t1); r := r || E'ПОМИЛКА: учень відкрив адмінку\n';
  exception when others then r := r || 'учень → адмінка: ' || sqlerrm || E'\n'; end;
  begin perform public._award(s1, 1000, 1000, 'хак', 'admin'); r := r || E'ПОМИЛКА: службова функція доступна anon\n';
  exception when others then r := r || 'службова _award для anon: ' || sqlerrm || E'\n'; end;
  begin
    select count(*) into n from public.students;
    r := r || 'пряме читання students як anon: ' || n || E' рядків (має бути 0)\n';
  exception when others then r := r || 'пряме читання students: ' || sqlerrm || E'\n'; end;

  raise exception 'ЗВІТ (транзакцію скасовано):%', r;
end $$;
