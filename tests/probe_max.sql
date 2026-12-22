-- лише читання: скільки всього можна заробити
do $$ begin raise exception 'MAXI %', (select jsonb_agg(jsonb_build_object('l', l.title, 'open', l.open,
 'tx', (select coalesce(sum(xp),0) from public.tasks t where t.lesson=l.id and active), 'tc', (select coalesce(sum(coins),0) from public.tasks t where t.lesson=l.id and active), 'tn', (select count(*) from public.tasks t where t.lesson=l.id and active),
 'gx', (select coalesce(sum(xp),0) from public.games g where g.lesson=l.id and active), 'gc', (select coalesce(sum(coins+bonus3),0) from public.games g where g.lesson=l.id and active), 'gn', (select count(*) from public.games g where g.lesson=l.id and active),
 'px', (select coalesce(sum(p.xp),0) from public.game_prizes p join public.games g on g.id=p.game_id where g.lesson=l.id), 'pc', (select coalesce(sum(p.coins),0) from public.game_prizes p join public.games g on g.id=p.game_id where g.lesson=l.id)) order by l.sort) from public.lessons l); end $$;
