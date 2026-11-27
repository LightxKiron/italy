-- Italy card game: Supabase schema. Run once in the Supabase SQL editor.
-- Contains no secrets.

create table if not exists public.docs (
  path       text primary key,
  topic      text not null default '',
  data       jsonb not null,
  updated_at timestamptz not null default now(),
  constraint docs_path_len check (char_length(path) <= 120),
  constraint docs_data_size check (pg_column_size(data) <= 200000)
);
create index if not exists docs_topic_idx on public.docs (topic);

-- topic = table code (path segment 2); a normal column so Realtime can filter on it
create or replace function public.docs_set_topic() returns trigger
language plpgsql as $$
begin
  new.topic := split_part(new.path, '/', 2);
  new.updated_at := now();
  return new;
end $$;
drop trigger if exists docs_topic on public.docs;
create trigger docs_topic before insert or update on public.docs
  for each row execute function public.docs_set_topic();

-- host accounts (filled by you, see README)
create table if not exists public.hosts (uid uuid primary key);
alter table public.hosts enable row level security;   -- no policies: clients cannot read or write it

create or replace function public.is_host() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.hosts where uid = auth.uid());
$$;
revoke all on function public.is_host() from public;
grant execute on function public.is_host() to authenticated;

alter table public.docs enable row level security;

-- path layout:
--   tables/CODE                public table state            read: everyone signed in   write: host
--   secret/CODE                full engine state             read/write: host only
--   hands/CODE/u/UID           one player's cards            read: that player + host   write: host
--   intents/CODE/u/UID         a player's move               read: that player + host   write: that player
--   joins/CODE/u/UID           "I am at this table"          read: that player + host   write: that player
--   profiles/UID               display name                  read: everyone signed in   write: that user

drop policy if exists docs_select on public.docs;
create policy docs_select on public.docs for select to authenticated using (
  public.is_host()
  or split_part(path, '/', 1) in ('tables', 'profiles')
  or (split_part(path, '/', 1) in ('hands', 'intents', 'joins')
      and split_part(path, '/', 3) = 'u'
      and split_part(path, '/', 4) = auth.uid()::text)
);

drop policy if exists docs_insert on public.docs;
create policy docs_insert on public.docs for insert to authenticated with check (
  (public.is_host() and split_part(path, '/', 1) in ('tables', 'secret', 'hands'))
  or (split_part(path, '/', 1) in ('intents', 'joins')
      and split_part(path, '/', 3) = 'u'
      and split_part(path, '/', 4) = auth.uid()::text)
  or (split_part(path, '/', 1) = 'profiles'
      and split_part(path, '/', 2) = auth.uid()::text
      and char_length(coalesce(data->>'name', '')) between 1 and 24)
);

drop policy if exists docs_update on public.docs;
create policy docs_update on public.docs for update to authenticated using (
  (public.is_host() and split_part(path, '/', 1) in ('tables', 'secret', 'hands'))
  or (split_part(path, '/', 1) in ('intents', 'joins')
      and split_part(path, '/', 3) = 'u'
      and split_part(path, '/', 4) = auth.uid()::text)
  or (split_part(path, '/', 1) = 'profiles' and split_part(path, '/', 2) = auth.uid()::text)
) with check (
  (public.is_host() and split_part(path, '/', 1) in ('tables', 'secret', 'hands'))
  or (split_part(path, '/', 1) in ('intents', 'joins')
      and split_part(path, '/', 3) = 'u'
      and split_part(path, '/', 4) = auth.uid()::text)
  or (split_part(path, '/', 1) = 'profiles'
      and split_part(path, '/', 2) = auth.uid()::text
      and char_length(coalesce(data->>'name', '')) between 1 and 24)
);

drop policy if exists docs_delete on public.docs;
create policy docs_delete on public.docs for delete to authenticated using (
  public.is_host()
);

-- Realtime
alter table public.docs replica identity full;
do $$ begin
  alter publication supabase_realtime add table public.docs;
exception when duplicate_object then null;
end $$;

grant select, insert, update, delete on public.docs to authenticated;
