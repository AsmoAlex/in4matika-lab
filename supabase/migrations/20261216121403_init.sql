-- in4 lab: перевірка зв'язку GitHub -> Supabase
create table if not exists public.app_meta (
  key   text primary key,
  value text not null,
  updated_at timestamptz not null default now()
);
alter table public.app_meta enable row level security;
create policy "app_meta readable" on public.app_meta for select using (true);
insert into public.app_meta (key, value) values ('schema', 'v0-init')
  on conflict (key) do update set value = excluded.value, updated_at = now();

create or replace function public.ping() returns text
  language sql stable security definer set search_path = public
  as $$ select 'in4 ok ' || now()::text $$;
grant execute on function public.ping() to anon, authenticated;
