-- Fixes from the security review of offers and contact requests (20261115065819, 20261115070907).

-------------------------------------------------------------------------------
-- A decline stays private: a company may hold one unaccepted request per person for good, so asking again after a
-- decline gets the same answer as a request still waiting ('request_open'), and nobody is asked twice.
-------------------------------------------------------------------------------
drop index public.contact_requests_one_open_idx;
create unique index contact_requests_one_unaccepted_idx on public.contact_requests (company_id, person_id) where status <> 'accepted';

create or replace function public.send_contact_request(company uuid, person uuid, message text)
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
  if exists (select 1 from public.contact_requests r
             where r.company_id = company and r.person_id = person and r.status in ('pending', 'declined')) then
    raise exception 'request_open';
  end if;
  insert into public.contact_requests (company_id, person_id, sent_by, message)
    values (company, person, me, btrim(message)) returning id into request;
  perform private.notify(person, 'contact_request', jsonb_build_object('company_id', company), me, request);
  return request;
end;
$$;

-------------------------------------------------------------------------------
-- Accepting opens a chat only with someone still on the company's staff, so a person who left cannot keep talking in
-- the company's name.
-------------------------------------------------------------------------------
create or replace function public.accept_contact_request(request uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  sender uuid;
  company uuid;
  offer text;
  pair text;
  conversation uuid;
begin
  update public.contact_requests set status = 'accepted', decided_at = now()
  where id = request and person_id = me and status = 'pending'
  returning sent_by, company_id, message into sender, company, offer;
  if not found then
    raise exception 'request_not_found';
  end if;
  if sender is null
    or not exists (select 1 from public.profiles p where p.id = sender and p.deleted_at is null and p.suspended_at is null)
    or not exists (select 1 from public.company_members m where m.company_id = company and m.user_id = sender) then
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

-------------------------------------------------------------------------------
-- An offer's view and opt-in counts are for the company's own staff, not for everyone who sees the offer.
-------------------------------------------------------------------------------
revoke select on public.company_offers from authenticated;
grant select (id, company_id, kind, title, details, starts_on, ends_on, created_at) on public.company_offers to authenticated;

create function public.company_offer_counts(company uuid)
returns table (offer_id uuid, view_count integer, opt_in_count integer)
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
    select o.id, o.view_count, o.opt_in_count from public.company_offers o
    where o.company_id = company
    order by o.starts_on desc, o.id
    -- The same latest offers the dashboard lists.
    limit 100;
end;
$$;

revoke execute on function public.company_offer_counts (uuid) from public, anon;
grant execute on function public.company_offer_counts (uuid) to authenticated;
