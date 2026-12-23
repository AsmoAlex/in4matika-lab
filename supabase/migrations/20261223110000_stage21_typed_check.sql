-- Етап 21: одна велика порція тексту (підказка клавіатури, автозаміна) більше не блокує завдання назавжди.
-- Такі символи просто не рахуються набраними; вставлений цілком код і далі не проходить, бо 60% має бути з клавіатури.
do $$
declare src text; upd text;
begin
  select pg_get_functiondef('public.student_task_done(text, text, jsonb)'::regprocedure) into src;
  upd := replace(src, 'if pastes > 0 or len < 1 or typed', 'if len < 1 or typed');
  upd := replace(upd, 'Схоже, код не набраний вручну. Перепиши його сам — і нагорода твоя!',
    'Код правильний, але більша його частина з’явилася одним шматком. Зітри цю частину, набери її з клавіатури й запусти ще раз — нагорода зарахується.');
  if upd = src or upd like '%pastes > 0%' then raise exception 'Не вдалося оновити student_task_done'; end if;
  execute upd;
end $$;
