-- Chạy file này một lần trong Supabase: SQL Editor → New query → dán vào → Run
create table if not exists public.members (email text primary key);
create table if not exists public.trip   (id text primary key, data jsonb not null, updated_at timestamptz default now());
create table if not exists public.stops  (id text primary key, data jsonb not null, updated_at timestamptz default now());
create table if not exists public.places (id text primary key, data jsonb not null, updated_at timestamptz default now());

create or replace function public.is_member() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.members m where lower(m.email) = lower(coalesce(auth.jwt()->>'email','')));
$$;

alter table public.members enable row level security;
alter table public.trip    enable row level security;
alter table public.stops   enable row level security;
alter table public.places  enable row level security;

drop policy if exists "read own membership" on public.members;
create policy "read own membership" on public.members for select to authenticated
  using (lower(email) = lower(coalesce(auth.jwt()->>'email','')));

do $$ declare t text; begin
  foreach t in array array['trip','stops','places'] loop
    execute format('drop policy if exists "members all" on public.%I', t);
    execute format('create policy "members all" on public.%I for all to authenticated using (public.is_member()) with check (public.is_member())', t);
  end loop;
end $$;

-- Cập nhật realtime để mọi người thấy thay đổi ngay
do $$ begin
  begin alter publication supabase_realtime add table public.trip;   exception when duplicate_object then null; end;
  begin alter publication supabase_realtime add table public.stops;  exception when duplicate_object then null; end;
  begin alter publication supabase_realtime add table public.places; exception when duplicate_object then null; end;
end $$;
