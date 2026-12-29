-- Етап 35c: просимо відповідь без стиснення (pg_net не розпаковує gzip) і разова проба варіантів для tests/air_diag.sql.
create table public.air_probe (id bigint primary key, what text not null);
alter table public.air_probe enable row level security;
revoke all on public.air_probe from public, anon, authenticated;
insert into public.air_probe
select net.http_get(url := u, headers := h, timeout_milliseconds := 10000), w from (values
  ('v3 identity', 'https://siren.pp.ua/api/v3/alerts/regionHistory?regionId=969', '{"Accept-Encoding":"identity"}'::jsonb),
  ('v3 identity new url', 'https://siren.pp.ua/api/v3/alerts/regionHistory?regionId=0969', '{"Accept-Encoding":"identity"}'::jsonb),
  ('v3 no-gzip q0', 'https://siren.pp.ua/api/v3/alerts/regionHistory?regionId=969', '{"Accept-Encoding":"gzip;q=0, identity;q=1"}'::jsonb),
  ('v3 list', 'https://siren.pp.ua/api/v3/alerts/969', '{"Accept-Encoding":"identity"}'::jsonb),
  ('v1', 'https://siren.pp.ua/uasiren/v1/regions/969/alerts', '{}'::jsonb),
  ('v1 identity', 'https://siren.pp.ua/uasiren/v1/regions/969/alerts', '{"Accept-Encoding":"identity"}'::jsonb)) x(w, u, h);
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
    select net.http_get(url := 'https://siren.pp.ua/api/v3/alerts/regionHistory?regionId=' || r.id, headers := '{"Accept-Encoding":"identity"}'::jsonb, timeout_milliseconds := 10000), r.id from public.air_regions r;
  end if;
end $$;
