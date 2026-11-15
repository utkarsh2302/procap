-- A suspended account (three confirmed violations) disappears everywhere a deleted one does (security review of the
-- staff and moderation change). Profiles' own rule already hid both; these functions run with definer rights and
-- checked only deleted_at, so a suspended person could still be suggested, messaged, invited, added to groups,
-- notified, shown on their public web page, or keep a staff role. Each function below is unchanged apart from
-- "suspended_at is null" next to every "deleted_at is null" (and, for trending, skipping hidden posts).

CREATE OR REPLACE FUNCTION public.add_group_members(conversation uuid, people uuid[])
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  me uuid := auth.uid();
begin
  if not private.is_group_admin(conversation) then
    raise exception 'not_admin';
  end if;
  if exists (select 1 from unnest(people) person where person = me or not private.are_connected(me, person)) then
    raise exception 'not_connected';
  end if;
  insert into public.conversation_members (conversation_id, user_id)
    select conversation, person from (select distinct unnest(people) as person) chosen
    join public.profiles p on p.id = chosen.person and p.deleted_at is null and p.suspended_at is null
    on conflict do nothing;
  perform private.check_group_size(conversation);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.connection_requests()
 RETURNS TABLE(person_id uuid, full_name text, avatar_path text, city text, company_name text, requested_at timestamp with time zone)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select p.id, p.full_name, p.avatar_path, p.city, p.company_name, c.created_at
  from public.connections c
  join public.profiles p on p.id = c.requester_id and p.deleted_at is null and p.suspended_at is null
  where c.addressee_id = (select auth.uid()) and c.status = 'pending'
  order by c.created_at desc
  limit 50;
$function$
;

CREATE OR REPLACE FUNCTION public.connection_suggestions()
 RETURNS TABLE(person_id uuid, full_name text, avatar_path text, city text, company_name text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  with me as (
    select id, city, lower(company_name) as company from public.profiles where id = (select auth.uid()) and deleted_at is null and suspended_at is null
  ),
  candidates as (
    (select p.id, 0 as rank, p.created_at from public.profiles p, me
     where me.company is not null and lower(p.company_name) = me.company and p.deleted_at is null and p.suspended_at is null and p.id <> me.id
       and not exists (select 1 from public.connections c
                       where least(c.requester_id, c.addressee_id) = least(me.id, p.id)
                         and greatest(c.requester_id, c.addressee_id) = greatest(me.id, p.id)
                         and not (c.requester_id = me.id and c.withdrawn))
     order by p.created_at desc, p.id desc limit 20)
    union all
    (select p.id, 1 as rank, p.created_at from public.profiles p, me
     where p.city = me.city and p.deleted_at is null and p.suspended_at is null and p.id <> me.id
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
$function$
;

CREATE OR REPLACE FUNCTION public.create_community_group(name text, description text DEFAULT NULL::text, parent uuid DEFAULT NULL::uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
    select parent, name, description, p.city, me from public.profiles p where p.id = me and p.deleted_at is null and p.suspended_at is null
    returning id into community;
  if community is null then
    raise exception 'person_not_found';
  end if;
  insert into public.community_group_members (group_id, user_id, role) values (community, me, 'admin');
  return community;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.create_group(title text, people uuid[])
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  me uuid := auth.uid();
  conversation uuid;
begin
  if me is null or coalesce(cardinality(people), 0) = 0 then
    raise exception 'invalid_group';
  end if;
  if exists (select 1 from unnest(people) person where person = me or not private.are_connected(me, person)) then
    raise exception 'not_connected';
  end if;
  insert into public.conversations (kind, title, created_by) values ('group', title, me) returning id into conversation;
  insert into public.conversation_members (conversation_id, user_id, role) values (conversation, me, 'admin');
  insert into public.conversation_members (conversation_id, user_id)
    select conversation, person from (select distinct unnest(people) as person) chosen
    join public.profiles p on p.id = chosen.person and p.deleted_at is null and p.suspended_at is null;
  perform private.check_group_size(conversation);
  return conversation;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.my_connections(before_at timestamp with time zone DEFAULT NULL::timestamp with time zone, before_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(person_id uuid, full_name text, avatar_path text, city text, company_name text, connected_at timestamp with time zone)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select p.id, p.full_name, p.avatar_path, p.city, p.company_name, c.connected_at
  from public.connections c
  join public.profiles p
    on p.id = case when c.requester_id = (select auth.uid()) then c.addressee_id else c.requester_id end
   and p.deleted_at is null and p.suspended_at is null
  where (select auth.uid()) in (c.requester_id, c.addressee_id)
    and c.status = 'accepted'
    and (before_at is null or (c.connected_at, p.id) < (before_at, before_id))
  order by c.connected_at desc, p.id desc
  limit 20;
$function$
;

CREATE OR REPLACE FUNCTION private.notify(target_user uuid, kind text, payload jsonb DEFAULT '{}'::jsonb, actor_id uuid DEFAULT NULL::uuid, subject_id uuid DEFAULT NULL::uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if target_user is null or target_user = actor_id
     or not exists (select 1 from public.profiles p where p.id = target_user and p.deleted_at is null and p.suspended_at is null)
     or (actor_id is not null and not exists (select 1 from public.profiles p where p.id = notify.actor_id and p.deleted_at is null and p.suspended_at is null))
     or exists (select 1 from public.notification_settings s where s.user_id = target_user and s.kind = notify.kind and not s.enabled)
     or exists (
       select 1 from public.notifications n
       where n.user_id = target_user and n.kind = notify.kind and n.created_at > now() - interval '1 day'
         and n.actor_id is not distinct from notify.actor_id and n.subject_id is not distinct from notify.subject_id
     )
     or (select count(*) from (select 1 from public.notifications n
         where n.user_id = target_user and n.created_at > now() - interval '1 day' limit 20) recent) >= 20
  then
    return false;
  end if;
  insert into public.notifications (user_id, kind, payload, actor_id, subject_id)
    values (target_user, kind, payload, actor_id, subject_id);
  return true;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.public_profile(code text)
 RETURNS TABLE(full_name text, avatar_path text, city text, company_name text, skills text[], verified boolean, share_code text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select p.full_name, p.avatar_path, p.city, p.company_name, p.skills,
    exists (select 1 from public.verification_requests v where v.user_id = p.id and v.status = 'approved'),
    p.share_code
  from public.profiles p
  where p.share_code = code and p.deleted_at is null and p.suspended_at is null and private.has_consent(p.id, 'public_web_profile');
$function$
;

CREATE OR REPLACE FUNCTION public.record_invite(code text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  me uuid := auth.uid();
  inviter uuid;
begin
  select id into inviter from public.profiles where share_code = code and deleted_at is null and suspended_at is null;
  if inviter is null or inviter = me
     or not exists (select 1 from public.profiles where id = me and deleted_at is null and suspended_at is null and created_at > now() - interval '7 days') then
    return false;
  end if;
  insert into public.invites (invitee_id, inviter_id) values (me, inviter) on conflict do nothing;
  return found;
end;
$function$
;

CREATE OR REPLACE FUNCTION private.refresh_trending_hashtags()
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
  delete from public.trending_hashtags where true;
  insert into public.trending_hashtags (city, rank, tag, author_count)
  select city, rank, tag, author_count
  from (
    select author.city, h.tag, count(distinct p.author_id)::integer as author_count,
      row_number() over (partition by author.city order by count(distinct p.author_id) desc, h.tag) as rank
    from public.post_hashtags h
    join public.posts p on p.id = h.post_id and p.hidden_at is null
    join public.profiles author on author.id = p.author_id and author.deleted_at is null and author.suspended_at is null
    where h.post_created_at > now() - interval '7 days'
    group by author.city, h.tag
  ) ranked
  where rank <= 10;
$function$
;

CREATE OR REPLACE FUNCTION public.request_connection(person uuid)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  me uuid := auth.uid();
begin
  if me is null or person is null or person = me then
    raise exception 'invalid_person';
  end if;
  if (select count(*) from public.profiles where id in (me, person) and deleted_at is null and suspended_at is null) <> 2 then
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
$function$
;

CREATE OR REPLACE FUNCTION private.staff_role()
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select s.role from public.staff_members s
  join public.profiles p on p.id = s.user_id and p.deleted_at is null and p.suspended_at is null
  where s.user_id = (select auth.uid());
$function$
;

CREATE OR REPLACE FUNCTION public.start_direct_conversation(other_person uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  me uuid := auth.uid();
  pair text;
  conversation uuid;
  stranger boolean;
begin
  if me is null or other_person is null or other_person = me then
    raise exception 'invalid_person';
  end if;
  if (select count(*) from public.profiles where id in (me, other_person) and deleted_at is null and suspended_at is null) <> 2 then
    raise exception 'person_not_found';
  end if;
  pair := least(me::text, other_person::text) || ':' || greatest(me::text, other_person::text);
  select id into conversation from public.conversations where direct_key = pair;
  if conversation is not null then
    return conversation;
  end if;
  stranger := not private.are_connected(me, other_person);
  if stranger then
    -- One at a time per person, so parallel requests cannot pass the limit together.
    perform pg_advisory_xact_lock(hashtext('stranger-chats:' || me::text));
    -- 5 free chats with non-connections per person, for good (more come with packs and premium later).
    if (select count(*) from public.conversations where created_by = me and started_with_stranger) >= 5 then
      raise exception 'stranger_chat_limit';
    end if;
  end if;
  -- Two people starting the same chat at once: the second insert waits for the first, then finds it.
  insert into public.conversations (direct_key, created_by, started_with_stranger) values (pair, me, stranger)
    on conflict (direct_key) do nothing
    returning id into conversation;
  if conversation is null then
    select id into conversation from public.conversations where direct_key = pair;
    return conversation;
  end if;
  insert into public.conversation_members (conversation_id, user_id) values (conversation, me), (conversation, other_person);
  return conversation;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.verification_queue()
 RETURNS TABLE(request_id bigint, user_id uuid, full_name text, rera_number text, certificate_path text, requested_at timestamp with time zone)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.require_staff(array['verifier', 'admin']);
  return query
    select v.id, v.user_id, p.full_name, v.rera_number, v.certificate_path, v.created_at
    from public.verification_requests v
    join public.profiles p on p.id = v.user_id and p.deleted_at is null and p.suspended_at is null
    where v.status = 'pending'
    order by v.created_at
    limit 50;
end;
$function$
;

