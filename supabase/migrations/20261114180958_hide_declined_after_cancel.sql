-- Fix from the connections security review: cancelling a declined request kept its row (so it could not be sent
-- again), but that made cancel look different from cancelling a pending request (row gone, status 'none',
-- the person back in suggestions), which told the sender about the decline.
-- Now a cancelled declined request is marked withdrawn: hidden from the sender exactly as if deleted, and still
-- remembered, so asking again quietly recreates it as declined instead of putting it in front of the other person.

alter table public.connections add column withdrawn boolean not null default false;
-- Not granted to clients (only listed columns are), so the sender cannot read it either.

drop policy "People see the connections and requests they are part of" on public.connections;
create policy "People see the connections and requests they are part of"
  on public.connections for select to authenticated
  using ((select auth.uid()) = addressee_id or ((select auth.uid()) = requester_id and not withdrawn));

create or replace function public.connection_status(person uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((
    select case
      when c.status = 'accepted' then 'connected'
      when c.requester_id = (select auth.uid()) and c.withdrawn then 'none'
      when c.requester_id = (select auth.uid()) then 'requested'
      when c.status = 'pending' then 'request_received'
      else 'none' -- a request I declined: as if there were none
    end
    from public.connections c
    where least(c.requester_id, c.addressee_id) = least((select auth.uid()), person)
      and greatest(c.requester_id, c.addressee_id) = greatest((select auth.uid()), person)
  ), 'none');
$$;

create or replace function public.request_connection(person uuid)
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
  if found then
    return public.connection_status(person);
  end if;
  -- Asking again after cancelling a declined request: recreate it, still declined, as a fresh row (new time, counted
  -- by the daily limit) so it behaves exactly like a new pending request does.
  delete from public.connections where requester_id = me and addressee_id = person and withdrawn;
  if found then
    insert into public.connections (requester_id, addressee_id, status) values (me, person, 'declined');
    return public.connection_status(person);
  end if;
  -- A pair already linked any way (pending, declined, connected) stays as it is.
  insert into public.connections (requester_id, addressee_id) values (me, person) on conflict do nothing;
  return public.connection_status(person);
end;
$$;

create or replace function public.remove_connection(person uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  -- Declining their request.
  update public.connections set status = 'declined'
  where requester_id = person and addressee_id = me and status = 'pending';
  if found then
    return;
  end if;
  -- Cancelling my request that they declined: hide it like a deleted one. The old time keeps it out of the
  -- daily request count, as a deleted request would be.
  update public.connections set withdrawn = true, created_at = 'epoch'
  where requester_id = me and addressee_id = person and status = 'declined' and not withdrawn;
  if found then
    return;
  end if;
  delete from public.connections
  where status = 'accepted' and ((requester_id = me and addressee_id = person) or (requester_id = person and addressee_id = me))
     or (status = 'pending' and requester_id = me and addressee_id = person);
end;
$$;

-- Suggestions skip anyone linked to me, except a request of mine I withdrew (hidden from me, as if deleted).
create or replace function public.connection_suggestions()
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
                         and greatest(c.requester_id, c.addressee_id) = greatest(me.id, p.id)
                         and not (c.requester_id = me.id and c.withdrawn))
     order by p.created_at desc, p.id desc limit 20)
    union all
    (select p.id, 1 as rank, p.created_at from public.profiles p, me
     where p.city = me.city and p.deleted_at is null and p.id <> me.id
       and not exists (select 1 from public.connections c
                       where least(c.requester_id, c.addressee_id) = least(me.id, p.id)
                         and greatest(c.requester_id, c.addressee_id) = greatest(me.id, p.id)
                         and not (c.requester_id = me.id and c.withdrawn))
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
