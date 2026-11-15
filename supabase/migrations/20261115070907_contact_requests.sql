-- Contact requests (plan Task 9.3; defaults in docs/plans/company-accounts-plan.md): company staff send an associate
-- who lets companies find them a request with an offer. It arrives under Chat; accepting opens a chat with the sender
-- that starts with the offer; a decline is private (it keeps looking unanswered to the company). 30 a month per company.

create table public.contact_requests (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies (id) on delete cascade,
  person_id uuid not null references public.profiles (id) on delete cascade,
  sent_by uuid references public.profiles (id) on delete set null,
  message text not null check (char_length(btrim(message)) between 1 and 1000),
  status text not null default 'pending' check (status in ('pending', 'accepted', 'declined')),
  conversation_id uuid references public.conversations (id) on delete set null,
  created_at timestamptz not null default now(),
  decided_at timestamptz
);

-- One open request per company and person.
create unique index contact_requests_one_open_idx on public.contact_requests (company_id, person_id) where status = 'pending';
create index contact_requests_company_idx on public.contact_requests (company_id, created_at desc, id desc);
create index contact_requests_person_idx on public.contact_requests (person_id, created_at desc) where status = 'pending';

alter table public.contact_requests enable row level security;
revoke all on public.contact_requests from anon, authenticated;
-- The status is never readable directly, so a company cannot tell a decline from no answer.
grant select (id, company_id, person_id, created_at) on public.contact_requests to authenticated;

create policy "The company's staff and the person see a request" on public.contact_requests for select to authenticated
  using (person_id = (select auth.uid()) or private.company_role(company_id) is not null);

-- Company staff send a request to someone who lets companies find them. Returns the request's id.
create function public.send_contact_request(company uuid, person uuid, message text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  request uuid;
  month_start timestamptz := date_trunc('month', now() at time zone 'Asia/Kolkata') at time zone 'Asia/Kolkata';
begin
  if private.company_role(company) is null then
    raise exception 'not_company_staff' using errcode = '42501';
  end if;
  if not exists (select 1 from public.profiles p where p.id = person and p.deleted_at is null and p.suspended_at is null)
    or not private.has_consent(person, 'recruiter_visibility') then
    raise exception 'person_not_found';
  end if;
  -- One company's requests are counted one at a time, so parallel sends cannot pass the cap together.
  perform pg_advisory_xact_lock(hashtext('contact-requests:' || company::text));
  if (select count(*) from public.contact_requests r where r.company_id = company and r.created_at >= month_start) >= 30 then
    raise exception 'monthly_limit';
  end if;
  if exists (select 1 from public.contact_requests r where r.company_id = company and r.person_id = person and r.status = 'pending') then
    raise exception 'request_open';
  end if;
  insert into public.contact_requests (company_id, person_id, sent_by, message)
    values (company, person, me, btrim(message)) returning id into request;
  perform private.notify(person, 'contact_request', jsonb_build_object('company_id', company), me, request);
  return request;
end;
$$;

-- The signed-in person's open requests, newest first.
create function public.my_contact_requests()
returns table (request_id uuid, company_id uuid, company_name text, logo_path text, message text, created_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select r.id, c.id, c.name, c.logo_path, r.message, r.created_at
  from public.contact_requests r
  join public.companies c on c.id = r.company_id
  where r.person_id = (select auth.uid()) and r.status = 'pending'
  order by r.created_at desc
  -- 30 a month per company; a person with more open than this answers the newest first.
  limit 50;
$$;

-- Accepting opens (or reuses) the direct chat with the staff member who sent it, starting with the offer. It does not
-- count toward the person's free chats with non-connections: the company asked first. Returns the chat's id.
create function public.accept_contact_request(request uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  sender uuid;
  offer text;
  pair text;
  conversation uuid;
begin
  update public.contact_requests set status = 'accepted', decided_at = now()
  where id = request and person_id = me and status = 'pending'
  returning sent_by, message into sender, offer;
  if not found then
    raise exception 'request_not_found';
  end if;
  if sender is null or not exists (select 1 from public.profiles p where p.id = sender and p.deleted_at is null and p.suspended_at is null) then
    raise exception 'person_not_found';
  end if;
  pair := least(me::text, sender::text) || ':' || greatest(me::text, sender::text);
  insert into public.conversations (direct_key, created_by, started_with_stranger) values (pair, me, false)
    on conflict (direct_key) do nothing
    returning id into conversation;
  if conversation is null then
    select id into conversation from public.conversations where direct_key = pair;
  else
    insert into public.conversation_members (conversation_id, user_id) values (conversation, me), (conversation, sender);
  end if;
  insert into public.messages (conversation_id, sender_id, body) values (conversation, sender, offer);
  update public.contact_requests set conversation_id = conversation where id = request;
  return conversation;
end;
$$;

create function public.decline_contact_request(request uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.contact_requests set status = 'declined', decided_at = now()
  where id = request and person_id = (select auth.uid()) and status = 'pending';
  if not found then
    raise exception 'request_not_found';
  end if;
end;
$$;

-- A company's requests, newest first, 20 a page: 'accepted' or 'waiting' (a decline also shows as waiting).
create function public.company_contact_requests(company uuid, before_at timestamptz default null, before_id uuid default null)
returns table (request_id uuid, person_id uuid, person_name text, message text, created_at timestamptz, answer text)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if private.company_role(company) is null then
    raise exception 'not_company_staff' using errcode = '42501';
  end if;
  return query
    select r.id, r.person_id, p.full_name, r.message, r.created_at,
      case when r.status = 'accepted' then 'accepted' else 'waiting' end
    from public.contact_requests r
    join public.profiles p on p.id = r.person_id and p.deleted_at is null and p.suspended_at is null
    where r.company_id = company and (before_at is null or (r.created_at, r.id) < (before_at, before_id))
    order by r.created_at desc, r.id desc
    limit 20;
end;
$$;

-- How many requests the company sent this month (India time) out of its 30.
create function public.company_contact_quota(company uuid)
returns table (used integer, monthly_limit integer)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if private.company_role(company) is null then
    raise exception 'not_company_staff' using errcode = '42501';
  end if;
  return query
    select count(*)::integer, 30
    from public.contact_requests r
    where r.company_id = company
      and r.created_at >= date_trunc('month', now() at time zone 'Asia/Kolkata') at time zone 'Asia/Kolkata';
end;
$$;

revoke execute on function public.send_contact_request (uuid, uuid, text), public.my_contact_requests (),
  public.accept_contact_request (uuid), public.decline_contact_request (uuid),
  public.company_contact_requests (uuid, timestamptz, uuid), public.company_contact_quota (uuid) from public, anon;
grant execute on function public.send_contact_request (uuid, uuid, text), public.my_contact_requests (),
  public.accept_contact_request (uuid), public.decline_contact_request (uuid),
  public.company_contact_requests (uuid, timestamptz, uuid), public.company_contact_quota (uuid) to authenticated;

-- The data export includes the contact requests a person received. Unchanged apart from 'contact_requests'.
CREATE OR REPLACE FUNCTION public.export_my_data()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  with me as (select (select auth.uid()) as id)
  select jsonb_build_object(
    'exported_at', now(),
    'profile', (select to_jsonb(p) - 'deleted_at' from public.profiles p, me where p.id = me.id),
    'consents', (select coalesce(jsonb_agg(to_jsonb(c) order by c.created_at), '[]') from public.consents c, me where c.user_id = me.id),
    'posts', (select coalesce(jsonb_agg(to_jsonb(p) order by p.created_at), '[]') from public.posts p, me where p.author_id = me.id),
    'comments', (select coalesce(jsonb_agg(to_jsonb(c) order by c.created_at), '[]') from public.post_comments c, me where c.author_id = me.id),
    'likes', (select coalesce(jsonb_agg(to_jsonb(l) order by l.created_at), '[]') from public.post_likes l, me where l.user_id = me.id),
    'connections', (select coalesce(jsonb_agg(jsonb_build_object(
        'with', case when c.requester_id = me.id then c.addressee_id else c.requester_id end,
        'connected_at', c.connected_at) order by c.connected_at), '[]')
      from public.connections c, me where me.id in (c.requester_id, c.addressee_id) and c.status = 'accepted'),
    'follows', (select coalesce(jsonb_agg(to_jsonb(f) order by f.created_at), '[]') from public.follows f, me where f.follower_id = me.id),
    'offer_views', (select coalesce(jsonb_agg(to_jsonb(v) order by v.created_at), '[]') from public.offer_views v, me where v.user_id = me.id),
    'offer_opt_ins', (select coalesce(jsonb_agg(to_jsonb(o) order by o.created_at), '[]') from public.offer_opt_ins o, me where o.user_id = me.id),
    'contact_requests', (select coalesce(jsonb_agg(jsonb_build_object('company_id', r.company_id, 'message', r.message,
        'status', r.status, 'created_at', r.created_at, 'decided_at', r.decided_at) order by r.created_at), '[]')
      from public.contact_requests r, me where r.person_id = me.id),
    'company_follows', (select coalesce(jsonb_agg(to_jsonb(f) order by f.created_at), '[]') from public.company_follows f, me where f.user_id = me.id),
    'messages_sent', (select coalesce(jsonb_agg(to_jsonb(m) order by m.created_at), '[]') from (
        select m.* from public.messages m, me where m.sender_id = me.id order by m.created_at desc limit 10000) m),
    'groups', (select coalesce(jsonb_agg(jsonb_build_object('group_id', g.group_id, 'role', g.role, 'joined_at', g.joined_at)), '[]')
      from public.community_group_members g, me where g.user_id = me.id),
    'group_threads', (select coalesce(jsonb_agg(to_jsonb(t) order by t.created_at), '[]') from public.group_threads t, me where t.author_id = me.id),
    'group_replies', (select coalesce(jsonb_agg(to_jsonb(r) order by r.created_at), '[]') from public.group_thread_replies r, me where r.author_id = me.id),
    'reports_made', (select coalesce(jsonb_agg(to_jsonb(r) - 'resolved_by' order by r.created_at), '[]') from public.reports r, me where r.reporter_id = me.id),
    'notifications', (select coalesce(jsonb_agg(to_jsonb(n) order by n.created_at), '[]') from public.notifications n, me where n.user_id = me.id),
    'verification_requests', (select coalesce(jsonb_agg(to_jsonb(v) - 'reviewed_by' order by v.created_at), '[]') from public.verification_requests v, me where v.user_id = me.id),
    'invited_by', (select i.inviter_id from public.invites i, me where i.invitee_id = me.id),
    'events', (select coalesce(jsonb_agg(to_jsonb(e) order by e.occurred_at), '[]') from (
        select e.* from public.events e, me where e.user_id = me.id order by e.occurred_at desc limit 10000) e)
  );
$function$

;
