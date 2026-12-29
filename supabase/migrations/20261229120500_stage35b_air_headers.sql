-- Етап 35b: pg_net сам додає User-Agent; другий такий заголовок siren.pp.ua відхиляє (HTTP 400).
create or replace function public._air_poll() returns void
language plpgsql volatile security definer set search_path = public, extensions
as $$
declare q record; h integer := extract(hour from now() at time zone 'Europe/Kyiv');
begin
  for q in select a.id, a.region_id, r.status_code, r.content, r.error_msg, r.created from public.air_requests a join net._http_response r on r.id = a.id order by a.id loop
    begin
      if q.status_code is distinct from 200 then raise exception '%', coalesce(q.error_msg, 'HTTP ' || q.status_code || ' ' || left(coalesce(q.content, ''), 80)); end if;
      perform public._air_store(q.region_id, q.content::jsonb, q.created);
    exception when others then update public.air_regions set last_error = left(to_char(now() at time zone 'Europe/Kyiv', 'DD.MM HH24:MI ') || sqlerrm, 200) where id = q.region_id;
    end;
    delete from public.air_requests where id = q.id;
  end loop;
  delete from public.air_requests where at < now() - interval '15 minutes';
  if h between 7 and 20 or extract(minute from now())::integer % 10 = 0 then
    insert into public.air_requests (id, region_id)
    select net.http_get(url := 'https://siren.pp.ua/api/v3/alerts/regionHistory?regionId=' || r.id, timeout_milliseconds := 10000), r.id from public.air_regions r;
  end if;
end $$;
