-- Staff panel hardening (security review of the web panel, a6fc2fb).

-------------------------------------------------------------------------------
-- Staff sign-in attempts are limited per network address and per phone. The panel's server signs staff in, so
-- Supabase Auth's own per-address limits would count the server, not the person trying. Only the web server (service
-- role) records attempts, so nobody can lock out someone else's address.
-------------------------------------------------------------------------------
create table private.staff_sign_in_attempts (
  attempt_key text not null,
  attempted_at timestamptz not null default now()
);

create index staff_sign_in_attempts_key_idx on private.staff_sign_in_attempts (attempt_key, attempted_at desc);

-- True, and counted, when [caller_ip] has had fewer than 20 tries and [phone] fewer than 10 in the last 10 minutes.
create function public.allow_staff_sign_in(caller_ip text, phone text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  ip_key text := 'ip:' || left(caller_ip, 64);
  phone_key text := 'phone:' || left(phone, 16);
begin
  -- One address's tries run one at a time, so a burst of parallel requests cannot slip past.
  perform pg_advisory_xact_lock(hashtext(ip_key));
  if (select count(*) from (select 1 from private.staff_sign_in_attempts
        where attempt_key = ip_key and attempted_at > now() - interval '10 minutes' limit 20) recent) >= 20
    or (phone is not null and (select count(*) from (select 1 from private.staff_sign_in_attempts
        where attempt_key = phone_key and attempted_at > now() - interval '10 minutes' limit 10) recent) >= 10) then
    return false;
  end if;
  insert into private.staff_sign_in_attempts (attempt_key) values (ip_key);
  if phone is not null then
    insert into private.staff_sign_in_attempts (attempt_key) values (phone_key);
  end if;
  return true;
end;
$$;

revoke execute on function public.allow_staff_sign_in (text, text) from public, anon, authenticated;
grant execute on function public.allow_staff_sign_in (text, text) to service_role;

select cron.schedule('forget-staff-sign-in-attempts', '15 4 * * *',
  $$delete from private.staff_sign_in_attempts where attempted_at < now() - interval '1 day'$$);

-------------------------------------------------------------------------------
-- Applicants see their own requests but not which verifier reviewed them (the person deciding stays private).
-------------------------------------------------------------------------------
revoke select on public.verification_requests from authenticated;
grant select (id, user_id, rera_number, certificate_path, status, rejection_reason, reviewed_at, created_at)
  on public.verification_requests to authenticated;

-------------------------------------------------------------------------------
-- A verifier cannot approve or reject their own request; an admin must.
-------------------------------------------------------------------------------
create or replace function public.review_verification(request_id bigint, approve boolean, reason text default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := private.require_staff(array['verifier', 'admin']);
  person uuid;
begin
  if not approve and coalesce(btrim(reason), '') = '' then
    raise exception 'reason_needed';
  end if;
  if private.staff_role() <> 'admin'
    and exists (select 1 from public.verification_requests v where v.id = request_id and v.user_id = me) then
    raise exception 'admin_needed';
  end if;
  update public.verification_requests
  set status = case when approve then 'approved' else 'rejected' end,
      rejection_reason = case when approve then null else reason end,
      reviewed_by = me, reviewed_at = now()
  where id = request_id and status = 'pending'
  returning user_id into person;
  if person is null then
    raise exception 'request_not_found';
  end if;
  update public.profiles
  set verified = exists (select 1 from public.verification_requests v where v.user_id = person and v.status = 'approved')
  where id = person;
  perform private.notify(person, case when approve then 'verification_approved' else 'verification_rejected' end, '{}', null, null);
  perform private.audit(case when approve then 'verification.approve' else 'verification.reject' end,
    'verification_requests', request_id::text, jsonb_build_object('person', person));
end;
$$;

-------------------------------------------------------------------------------
-- The data export leaves out the reviewing verifier too. Unchanged apart from "- 'reviewed_by'" on
-- verification_requests.
-------------------------------------------------------------------------------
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
