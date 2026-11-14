-- Fixes from the reviews of groups, connections and chat ticks.

-- 1. Groups (security review): removal from a group did not reach its sub-groups, so a removed member kept reading,
--    posting and moderating there, and could nest groups deeper. A person's role in a sub-group now counts only while
--    they are a member of its group; every policy and admin action goes through this one function.
create or replace function private.community_role(community uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when g.parent_id is not null
      and coalesce((select pm.role from public.community_group_members pm
                    where pm.group_id = g.parent_id and pm.user_id = (select auth.uid())), 'removed') = 'removed'
      then 'removed'
    else (select m.role from public.community_group_members m where m.group_id = g.id and m.user_id = (select auth.uid()))
  end
  from public.community_groups g
  where g.id = community;
$$;

-- Sub-groups go one level deep only.
create or replace function public.create_community_group(name text, description text default null, parent uuid default null)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  community uuid;
begin
  if parent is not null then
    if coalesce(private.community_role(parent), 'removed') = 'removed' then
      raise exception 'not_a_member';
    end if;
    if (select parent_id from public.community_groups where id = parent) is not null then
      raise exception 'sub_group_of_sub_group';
    end if;
  end if;
  insert into public.community_groups (parent_id, name, description, city, created_by)
    select parent, name, description, p.city, me from public.profiles p where p.id = me and p.deleted_at is null
    returning id into community;
  if community is null then
    raise exception 'person_not_found';
  end if;
  insert into public.community_group_members (group_id, user_id, role) values (community, me, 'admin');
  return community;
end;
$$;

-- 2. Connections (code review): someone who declined a request could never connect with that person, because their
--    own request hit the declined row and did nothing. Asking now accepts a request they declined earlier (the other
--    person had asked first); if the other person has since withdrawn it, a fresh request is made.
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
  -- They asked first (pending, or declined by me but not withdrawn): connect.
  update public.connections set status = 'accepted', connected_at = now()
  where requester_id = person and addressee_id = me and status in ('pending', 'declined') and not withdrawn;
  if found then
    return public.connection_status(person);
  end if;
  -- Their request to me, declined by me and then withdrawn by them: start over with my own request.
  delete from public.connections where requester_id = person and addressee_id = me and withdrawn;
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

-- 3. Ticks (code review): least() ignores NULL, so an empty chat could be marked read up to any time the phone sent,
--    and later messages showed as read. Read the newest message time first and stop when there is none.
create or replace function public.mark_chat_seen(conversation uuid, up_to timestamptz, shown boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  newest timestamptz;
  delivered timestamptz;
  read timestamptz;
begin
  select last_message_at into newest from public.conversations where id = conversation;
  if newest is null then
    return; -- no messages yet
  end if;
  -- Never past the newest message, so a wrong phone clock cannot mark future messages as read.
  up_to := least(up_to, newest);
  update public.conversation_members
  set delivered_up_to = greatest(delivered_up_to, up_to),
      read_up_to = case when shown then greatest(read_up_to, up_to) else read_up_to end
  where conversation_id = conversation and user_id = me
    and (delivered_up_to is null or delivered_up_to < up_to or (shown and (read_up_to is null or read_up_to < up_to)))
  returning delivered_up_to, read_up_to into delivered, read;
  if found then
    perform realtime.send(
      jsonb_build_object('user_id', me, 'delivered_up_to', delivered, 'read_up_to', read),
      'receipt',
      'conversation:' || conversation,
      true
    );
  end if;
end;
$$;

-- With (1), a sub-group's role reads 'removed' for anyone outside its group, so joining checks the person's own
-- removal first, then that they are in the group.
create or replace function public.join_community_group(community uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  parent uuid;
begin
  select parent_id into parent from public.community_groups where id = community;
  if not found then
    raise exception 'group_not_found';
  end if;
  if exists (select 1 from public.community_group_members
             where group_id = community and user_id = auth.uid() and role = 'removed') then
    raise exception 'removed_from_group';
  end if;
  if parent is not null and coalesce(private.community_role(parent), 'removed') = 'removed' then
    raise exception 'not_a_member';
  end if;
  insert into public.community_group_members (group_id, user_id) values (community, auth.uid()) on conflict do nothing;
end;
$$;
