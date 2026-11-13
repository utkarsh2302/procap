-- Shared tables used by both partners' features: profiles, consents, events, notifications, audit log.
-- Rules (CLAUDE.md): row-level security on every table, times in UTC, cursor-friendly indexes.

-- Functions and partitions that the API must never expose live in `private`, which PostgREST does not serve.
create schema if not exists private;
grant usage on schema private to authenticated;

create extension if not exists moddatetime with schema extensions;
create extension if not exists pg_cron;

-------------------------------------------------------------------------------
-- profiles: one row per person, created by the person during onboarding.
-------------------------------------------------------------------------------
create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  full_name text not null check (char_length(btrim(full_name)) between 1 and 80),
  avatar_path text check (char_length(avatar_path) <= 300),
  city text not null check (city ~ '^[a-z][a-z_]{1,39}$'),
  company_name text check (char_length(btrim(company_name)) between 1 and 120),
  preferred_language text not null default 'en' check (preferred_language in ('en', 'hi')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  -- Set when the person deletes their account; rows are removed for good after 30 days.
  deleted_at timestamptz
);

create index profiles_city_idx on public.profiles (city) where deleted_at is null;

create trigger profiles_updated_at before update on public.profiles
  for each row execute function extensions.moddatetime (updated_at);

alter table public.profiles enable row level security;

-- People write only the fields they own; system fields such as deleted_at stay server-side.
revoke insert, update, delete on public.profiles from anon, authenticated;
grant insert (id, full_name, avatar_path, city, company_name, preferred_language) on public.profiles to authenticated;
grant update (full_name, avatar_path, city, company_name, preferred_language) on public.profiles to authenticated;

create policy "Signed-in people see profiles that are not deleted"
  on public.profiles for select to authenticated
  using (deleted_at is null);

create policy "People create their own profile"
  on public.profiles for insert to authenticated
  with check (id = (select auth.uid()));

create policy "People edit their own profile"
  on public.profiles for update to authenticated
  using (id = (select auth.uid()) and deleted_at is null)
  with check (id = (select auth.uid()));

-------------------------------------------------------------------------------
-- consents: append-only record of every consent choice. The latest row per kind is the current choice.
-------------------------------------------------------------------------------
create table public.consents (
  id bigint generated always as identity primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  -- The consent switches from the PRD's data table. `core` is the one required to use the app.
  kind text not null check (kind in (
    'core', 'personalised_feed', 'ad_targeting', 'location', 'chat_analysis', 'recruiter_visibility'
  )),
  granted boolean not null,
  -- Which version of the notice the person saw when choosing (DPDP: notice with or before consent).
  notice_version text not null check (notice_version ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'),
  created_at timestamptz not null default now()
);

create index consents_latest_idx on public.consents (user_id, kind, created_at desc, id desc);

alter table public.consents enable row level security;

revoke insert, update, delete on public.consents from anon, authenticated;
grant insert (kind, granted, notice_version) on public.consents to authenticated;

create policy "People see their own consent history"
  on public.consents for select to authenticated
  using (user_id = (select auth.uid()));

create policy "People record their own consent choices"
  on public.consents for insert to authenticated
  with check (user_id = (select auth.uid()));

-- The current choice for any person. In `private` so policies and server functions can use it,
-- while the API cannot be used to look up someone else's choices.
create function private.has_consent(target_user uuid, consent_kind text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (
      select c.granted
      from public.consents c
      where c.user_id = target_user and c.kind = consent_kind
      order by c.created_at desc, c.id desc
      limit 1
    ),
    false
  );
$$;

revoke execute on function private.has_consent (uuid, text) from public;
grant execute on function private.has_consent (uuid, text) to authenticated, service_role;

-------------------------------------------------------------------------------
-- events: every view, like, share and skip, the raw material for the feed ranking.
-- Split by month so old months can be archived cheaply. Partitions live in `private`.
-------------------------------------------------------------------------------
create table public.events (
  id bigint generated always as identity,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null check (name ~ '^[a-z][a-z_]{1,59}$'),
  subject_type text check (subject_type ~ '^[a-z][a-z_]{1,39}$'),
  subject_id uuid,
  properties jsonb not null default '{}' check (jsonb_typeof(properties) = 'object' and pg_column_size(properties) <= 2048),
  occurred_at timestamptz not null default now(),
  primary key (id, occurred_at)
) partition by range (occurred_at);

create index events_user_idx on public.events (user_id, occurred_at desc);

-- Catches rows outside any monthly partition, so an insert never fails. It should stay empty.
create table private.events_default partition of public.events default;

alter table public.events enable row level security;

revoke select, insert, update, delete on public.events from anon, authenticated;
grant insert (name, subject_type, subject_id, properties) on public.events to authenticated;

create policy "People log their own events"
  on public.events for insert to authenticated
  with check (user_id = (select auth.uid()));

-- Creates this month's partition and the next `months_ahead` months', if missing.
create function private.create_event_partitions(months_ahead integer default 2)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  month_start date;
begin
  for month_offset in 0..months_ahead loop
    month_start := (date_trunc('month', now() at time zone 'utc') + make_interval(months => month_offset))::date;
    execute format(
      'create table if not exists private.%I partition of public.events for values from (%L) to (%L)',
      'events_' || to_char(month_start, 'YYYY_MM'),
      month_start,
      (month_start + interval '1 month')::date
    );
  end loop;
end;
$$;

revoke execute on function private.create_event_partitions (integer) from public;

select private.create_event_partitions();

-- Keep partitions two months ahead, so the default partition stays empty.
select cron.schedule('create-event-partitions', '0 3 1 * *', $$select private.create_event_partitions()$$);

-------------------------------------------------------------------------------
-- notifications: in-app notification list. Written only by the server (notify(), Task 7.1).
-------------------------------------------------------------------------------
create table public.notifications (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  kind text not null check (kind ~ '^[a-z][a-z_]{1,59}$'),
  payload jsonb not null default '{}' check (jsonb_typeof(payload) = 'object'),
  read_at timestamptz,
  created_at timestamptz not null default now()
);

create index notifications_user_idx on public.notifications (user_id, created_at desc, id desc);

alter table public.notifications enable row level security;

revoke insert, update, delete on public.notifications from anon, authenticated;
grant update (read_at) on public.notifications to authenticated;

create policy "People see their own notifications"
  on public.notifications for select to authenticated
  using (user_id = (select auth.uid()));

create policy "People mark their own notifications as read"
  on public.notifications for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

-------------------------------------------------------------------------------
-- audit_log: who on the BrickBytes team viewed or changed what (needed for 72-hour breach reporting).
-- No client access at all; only server code with the service role writes and reads it.
-------------------------------------------------------------------------------
create table public.audit_log (
  id bigint generated always as identity primary key,
  actor_id uuid references auth.users (id) on delete set null,
  action text not null check (action ~ '^[a-z][a-z_.]{1,79}$'),
  target_table text,
  target_id text,
  details jsonb not null default '{}' check (jsonb_typeof(details) = 'object'),
  created_at timestamptz not null default now()
);

create index audit_log_created_idx on public.audit_log (created_at desc);
create index audit_log_actor_idx on public.audit_log (actor_id, created_at desc);

alter table public.audit_log enable row level security;
revoke all on public.audit_log from anon, authenticated;
