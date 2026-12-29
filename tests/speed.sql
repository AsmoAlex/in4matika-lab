-- Швидкість звітів адмінки на справжніх даних. Відкочується.
do $$
declare aid uuid; adm text; r text := E'\n'; t timestamptz; q text;
begin
  insert into public.admins (username, pw_hash) values ('ci-' || md5(random()::text), 'x') returning id into aid;
  adm := public._new_token(); insert into public.sessions (token_hash, admin_id, expires_at) values (public._hash(adm), aid, now() + interval '1 hour');
  r := r || 'записів активності: ' || (select count(*) from public.activity) || ', тривог ' || (select count(*) from public.air_alarms) || E'\n';
  foreach q in array array['admin_analytics($1, null, null)', 'admin_insights($1)', 'admin_items($1)', 'admin_export_raw($1)', 'admin_day($1)', 'admin_live($1)'] loop
    t := clock_timestamp();
    begin execute 'select public.' || q using adm; r := r || q || ': ' || round(extract(epoch from clock_timestamp() - t) * 1000) || E' мс\n';
    exception when others then r := r || q || ': ' || sqlerrm || ' (' || round(extract(epoch from clock_timestamp() - t) * 1000) || E' мс)\n'; end;
  end loop;
  raise exception '%', r;
end $$;
