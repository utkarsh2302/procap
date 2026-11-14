-- Connections and follows (plan Task 5.1). All changes go through the functions below; the tables take no writes.

-------------------------------------------------------------------------------
-- connections: one row per pair. pending → accepted, or declined.
-------------------------------------------------------------------------------
create table public.connections (
  requester_id uuid not null references public.profiles (id) on delete cascade,
  addressee_id uuid not null references public.profiles (id) on delete cascade,
  -- A declined request stays, shown to the requester as still pending (as LinkedIn does), so it cannot be sent
  -- again and again to pester someone.
  status text not null default 'pending' check (status in ('pending', 'accepted', 'declined')),
  created_at timestamptz not null default now(),
  connected_at timestamptz,
  primary key (requester_id, addressee_id),
  check (requester_id <> addressee_id),
  check ((status = 'accepted') = (connected_at is not null))
);

-- One row per pair whichever way round it was sent.
create unique index connections_pair_idx
  on public.connections (least(requester_id, addressee_id), greatest(requester_id, addressee_id));
-- A person's connections, newest first, from either side of the pair.
create index connections_requester_idx on public.connections (requester_id, status, connected_at desc);
create index connections_addressee_idx on public.connections (addressee_id, status, created_at desc);

alter table public.connections enable row level security;
revoke insert, update, delete on public.connections from anon, authenticated;

-- What a declined request looks like to the person who sent it: still pending.
create policy "People see the connections and requests they are part of"
  on public.connections for select to authenticated
  using ((select auth.uid()) in (requester_id, addressee_id));

-- Column-level: the requester must not learn a request was declined, so status is read through connection_status().
revoke select on public.connections from authenticated;
grant select (requester_id, addressee_id, created_at, connected_at) on public.connections to authenticated;

-- True when the two people are connected. For policies and server functions (feed ranking, chat limits).
create function private.are_connected(person_a uuid, person_b uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.connections c
    where least(c.requester_id, c.addressee_id) = least(person_a, person_b)
      and greatest(c.requester_id, c.addressee_id) = greatest(person_a, person_b)
      and c.status = 'accepted'
  );
$$;

revoke execute on function private.are_connected (uuid, uuid) from public;
grant execute on function private.are_connected (uuid, uuid) to authenticated;

-- The signed-in person's link to [person]: 'none', 'requested' (sent by me, or declined by them),
-- 'request_received', or 'connected'.
create function public.connection_status(person uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((
    select case
      when c.status = 'accepted' then 'connected'
      when c.requester_id = (select auth.uid()) then 'requested'
      when c.status = 'pending' then 'request_received'
      else 'none' -- a request I declined: as if there were none
    end
    from public.connections c
    where least(c.requester_id, c.addressee_id) = least((select auth.uid()), person)
      and greatest(c.requester_id, c.addressee_id) = greatest((select auth.uid()), person)
  ), 'none');
$$;

-- Sends a connection request, or accepts theirs if they already asked. Returns the new connection_status().
create function public.request_connection(person uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  if me is null or person is null or person = me then
    raise exception 'invalid_person';
  end if;
  if (select count(*) from public.profiles where id in (me, person) and deleted_at is null) <> 2 then
    raise exception 'person_not_found';
  end if;
  -- They asked first (and I have not declined): connect.
  update public.connections set status = 'accepted', connected_at = now()
  where requester_id = person and addressee_id = me and status = 'pending';
  if not found then
    -- A pair already linked any way (pending, declined, connected) stays as it is.
    insert into public.connections (requester_id, addressee_id) values (me, person) on conflict do nothing;
  end if;
  return public.connection_status(person);
end;
$$;

-- Accepts [person]'s pending request to me.
create function public.accept_connection(person uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.connections set status = 'accepted', connected_at = now()
  where requester_id = person and addressee_id = (select auth.uid()) and status = 'pending';
$$;

-- Removes the link with [person]: cancels my request, ends our connection, or declines their request
-- (kept as declined, see above).
create function public.remove_connection(person uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  update public.connections set status = 'declined'
  where requester_id = person and addressee_id = me and status = 'pending';
  if found then
    return;
  end if;
  delete from public.connections
  where (requester_id = me and addressee_id = person) or (requester_id = person and addressee_id = me and status = 'accepted');
end;
$$;

-- Requests waiting for my answer, newest first. ponytail: capped at 50 instead of paged; page it if people
-- really collect more unanswered requests than that.
create function public.connection_requests()
returns table (person_id uuid, full_name text, avatar_path text, city text, company_name text, requested_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select p.id, p.full_name, p.avatar_path, p.city, p.company_name, c.created_at
  from public.connections c
  join public.profiles p on p.id = c.requester_id and p.deleted_at is null
  where c.addressee_id = (select auth.uid()) and c.status = 'pending'
  order by c.created_at desc
  limit 50;
$$;

-- My connections, newest first, 20 at a time by a (connected_at, person_id) cursor.
create function public.my_connections(before_at timestamptz default null, before_id uuid default null)
returns table (person_id uuid, full_name text, avatar_path text, city text, company_name text, connected_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select p.id, p.full_name, p.avatar_path, p.city, p.company_name, c.connected_at
  from public.connections c
  join public.profiles p
    on p.id = case when c.requester_id = (select auth.uid()) then c.addressee_id else c.requester_id end
   and p.deleted_at is null
  where (select auth.uid()) in (c.requester_id, c.addressee_id)
    and c.status = 'accepted'
    and (before_at is null or (c.connected_at, p.id) < (before_at, before_id))
  order by c.connected_at desc, p.id desc
  limit 20;
$$;

-------------------------------------------------------------------------------
-- Suggestions: same company first, then same city, newest members first, without anyone already linked.
-------------------------------------------------------------------------------
create index profiles_city_new_idx on public.profiles (city, created_at desc) where deleted_at is null;
create index profiles_company_new_idx on public.profiles (lower(company_name), created_at desc) where deleted_at is null;

-- Up to 20 people I may know. Each half reads its own index, so it stays fast with lakhs of people in a city.
create function public.connection_suggestions()
returns table (person_id uuid, full_name text, avatar_path text, city text, company_name text)
language sql
stable
security definer
set search_path = ''
as $$
  with me as (
    select id, city, lower(company_name) as company from public.profiles where id = (select auth.uid()) and deleted_at is null
  ),
  candidates as (
    (select p.id, 0 as rank, p.created_at from public.profiles p, me
     where me.company is not null and lower(p.company_name) = me.company and p.deleted_at is null and p.id <> me.id
       and not exists (select 1 from public.connections c
                       where least(c.requester_id, c.addressee_id) = least(me.id, p.id)
                         and greatest(c.requester_id, c.addressee_id) = greatest(me.id, p.id))
     order by p.created_at desc, p.id desc limit 20)
    union all
    (select p.id, 1 as rank, p.created_at from public.profiles p, me
     where p.city = me.city and p.deleted_at is null and p.id <> me.id
       and not exists (select 1 from public.connections c
                       where least(c.requester_id, c.addressee_id) = least(me.id, p.id)
                         and greatest(c.requester_id, c.addressee_id) = greatest(me.id, p.id))
     order by p.created_at desc, p.id desc limit 20)
  ),
  best as (
    select distinct on (id) id, rank, created_at from candidates order by id, rank
  )
  select p.id, p.full_name, p.avatar_path, p.city, p.company_name
  from best join public.profiles p on p.id = best.id
  order by best.rank, best.created_at desc, best.id desc
  limit 20;
$$;

-------------------------------------------------------------------------------
-- follows: see someone's posts without connecting (and companies later).
-------------------------------------------------------------------------------
create table public.follows (
  follower_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  followee_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (follower_id, followee_id),
  check (follower_id <> followee_id)
);

create index follows_followee_idx on public.follows (followee_id, created_at desc);

alter table public.follows enable row level security;
revoke insert, update, delete on public.follows from anon, authenticated;
grant insert (followee_id), delete on public.follows to authenticated;

create policy "People see whom they follow and who follows them"
  on public.follows for select to authenticated
  using ((select auth.uid()) in (follower_id, followee_id));

create policy "People follow others they can see, as themselves"
  on public.follows for insert to authenticated
  with check (follower_id = (select auth.uid()) and exists (select 1 from public.profiles p where p.id = followee_id));

create policy "People unfollow"
  on public.follows for delete to authenticated
  using (follower_id = (select auth.uid()));

-------------------------------------------------------------------------------
-- Access and limits
-------------------------------------------------------------------------------
revoke execute on function public.connection_status (uuid), public.request_connection (uuid), public.accept_connection (uuid),
  public.remove_connection (uuid), public.connection_requests (), public.my_connections (timestamptz, uuid),
  public.connection_suggestions ()
  from public, anon;
grant execute on function public.connection_status (uuid), public.request_connection (uuid), public.accept_connection (uuid),
  public.remove_connection (uuid), public.connection_requests (), public.my_connections (timestamptz, uuid),
  public.connection_suggestions ()
  to authenticated;

create trigger connections_rate_limit before insert on public.connections
  for each row execute function private.enforce_rate_limit('requester_id', '50', '1 day');
create trigger follows_rate_limit before insert on public.follows
  for each row execute function private.enforce_rate_limit('follower_id', '200', '1 day');
