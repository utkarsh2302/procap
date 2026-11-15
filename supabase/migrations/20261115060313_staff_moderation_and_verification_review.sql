-- Admin panel (plan Phase 8): staff roles (8.1), the moderation queue (8.2) and RERA verification review (8.3).
-- Staff are ProCap users with a role; they sign in with their phone like everyone else (PRD: phone OTP only).
-- Every staff action is a server function that checks the role and writes audit_log.

-------------------------------------------------------------------------------
-- Staff and audit
-------------------------------------------------------------------------------
create table public.staff_members (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  role text not null check (role in ('moderator', 'verifier', 'admin')),
  added_by uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now()
);

alter table public.staff_members enable row level security;
revoke insert, update, delete on public.staff_members from anon, authenticated;

-- The signed-in person's staff role, or null. Only while their account is live.
create function private.staff_role()
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select s.role from public.staff_members s
  join public.profiles p on p.id = s.user_id and p.deleted_at is null
  where s.user_id = (select auth.uid());
$$;

revoke execute on function private.staff_role () from public;
grant execute on function private.staff_role () to authenticated;

create policy "Staff see their own role; admins see all staff"
  on public.staff_members for select to authenticated
  using (user_id = (select auth.uid()) or private.staff_role() = 'admin');

-- What the admin panel asks first: which pages this person may open.
create function public.my_staff_role()
returns text
language sql
stable
security definer
set search_path = ''
as $$ select private.staff_role(); $$;

-- Refuses anyone whose role is not in [allowed]; returns the staff member's id.
create function private.require_staff(allowed text[])
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if coalesce(private.staff_role(), '') <> all (allowed) then
    raise exception 'not_staff' using errcode = '42501';
  end if;
  return auth.uid();
end;
$$;

-- Writes who did what, for every staff action (also needed for 72-hour breach reporting).
create function private.audit(action text, target_table text, target_id text, details jsonb default '{}')
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.audit_log (actor_id, action, target_table, target_id, details)
  values ((select auth.uid()), action, target_table, target_id, details);
$$;

revoke execute on function private.require_staff (text[]), private.audit (text, text, text, jsonb) from public;

-- Admins add and remove staff. The first admin is added by hand (docs/production-settings.md).
create function public.set_staff_role(person uuid, new_role text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := private.require_staff(array['admin']);
begin
  if new_role is null then
    if person = me then
      raise exception 'invalid_person';
    end if;
    delete from public.staff_members where user_id = person;
  else
    insert into public.staff_members (user_id, role, added_by) values (person, new_role, me)
      on conflict (user_id) do update set role = excluded.role, added_by = excluded.added_by;
  end if;
  perform private.audit('staff.set_role', 'staff_members', person::text, jsonb_build_object('role', new_role));
end;
$$;

-------------------------------------------------------------------------------
-- Hidden content, suspended accounts and the verified tick
-------------------------------------------------------------------------------
-- 'held': reported by several people, waiting for review; 'removed': a moderator took it down.
alter table public.posts
  add column hidden_at timestamptz,
  add column hidden_reason text check (hidden_reason in ('held', 'removed')),
  add constraint posts_hidden_check check ((hidden_at is null) = (hidden_reason is null));
alter table public.post_comments
  add column hidden_at timestamptz,
  add column hidden_reason text check (hidden_reason in ('held', 'removed')),
  add constraint post_comments_hidden_check check ((hidden_at is null) = (hidden_reason is null));
alter table public.messages
  add column hidden_at timestamptz,
  add column hidden_reason text check (hidden_reason in ('held', 'removed'));

-- Three confirmed violations suspend the account (PRD, Moderation).
alter table public.profiles
  add column suspended_at timestamptz,
  -- Shown as a tick next to the name everywhere; set only by RERA review.
  add column verified boolean not null default false;
grant select (verified) on public.profiles to authenticated;

drop policy "Signed-in people see profiles that are not deleted" on public.profiles;
create policy "Signed-in people see profiles that are not deleted or suspended"
  on public.profiles for select to authenticated
  using (deleted_at is null and suspended_at is null);

drop policy "People edit their own profile" on public.profiles;
create policy "People edit their own profile"
  on public.profiles for update to authenticated
  using (id = (select auth.uid()) and deleted_at is null and suspended_at is null)
  with check (id = (select auth.uid()));

drop policy "Signed-in people see posts by people whose profile they can see" on public.posts;
create policy "Signed-in people see posts that are not hidden, by people whose profile they can see"
  on public.posts for select to authenticated
  using (hidden_at is null and exists (select 1 from public.profiles p where p.id = posts.author_id));

drop policy "Signed-in people see comments on posts they can see, by people they can see" on public.post_comments;
create policy "Signed-in people see comments that are not hidden, on posts they can see, by people they can see"
  on public.post_comments for select to authenticated
  using (
    hidden_at is null
    and exists (select 1 from public.posts p where p.id = post_comments.post_id)
    and exists (select 1 from public.profiles a where a.id = post_comments.author_id)
  );

drop policy "Members read their conversations' messages, in groups only since they joined" on public.messages;
create policy "Members read their conversations' messages that are not hidden, in groups only since they joined"
  on public.messages for select to authenticated
  using (hidden_at is null and private.can_read_message(conversation_id, created_at));

-- The ranked feed reads posts directly (security definer), so it leaves hidden posts out itself.
create or replace function public.ranked_feed(as_of timestamptz default null, after_score numeric default null, after_id uuid default null)
returns table (post_id uuid, score numeric, scored_as_of timestamptz)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  my_city text;
begin
  as_of := coalesce(as_of, now());
  select p.city into my_city from public.profiles p where p.id = me and p.deleted_at is null and p.suspended_at is null;
  if my_city is null then
    return;
  end if;

  if not private.has_consent(me, 'personalised_feed') then
    return query
      select p.id, floor(extract(epoch from p.created_at) * 1000), as_of
      from public.posts p
      join public.profiles author on author.id = p.author_id and author.deleted_at is null and author.suspended_at is null
      where p.created_at <= as_of and p.hidden_at is null
        and (after_score is null or p.created_at < 'epoch'::timestamptz + (after_score + 1) * interval '1 millisecond')
        and (after_score is null or (floor(extract(epoch from p.created_at) * 1000), p.id) < (after_score, after_id))
      order by floor(extract(epoch from p.created_at) * 1000) desc, p.id desc
      limit 10;
    return;
  end if;

  return query
    with network as (
      select case when c.requester_id = me then c.addressee_id else c.requester_id end as person, 3.0 as boost
      from public.connections c
      where me in (c.requester_id, c.addressee_id) and c.status = 'accepted'
      union all
      select f.followee_id, 2.0 from public.follows f where f.follower_id = me
    ),
    boosts as (
      select person, sum(boost) as boost from network group by person
    ),
    candidates as (
      (select p.id from public.posts p join boosts b on b.person = p.author_id
       where p.created_at <= as_of and p.created_at > as_of - interval '7 days'
       order by p.created_at desc limit 500)
      union
      (select p.id from public.posts p
       where p.city = my_city and p.created_at <= as_of and p.created_at > as_of - interval '3 days'
       order by p.created_at desc limit 300)
      union
      (select p.id from public.posts p where p.created_at <= as_of order by p.created_at desc, p.id desc limit 200)
    ),
    scored as (
      select p.id,
        (coalesce(b.boost, 0)
          + case when p.city = my_city then 1 else 0 end
          + ln(1 + p.like_count + 2 * p.comment_count)
          - extract(epoch from (as_of - p.created_at)) / 43200.0
        )::numeric(20, 9) as score
      from candidates c
      join public.posts p on p.id = c.id and p.hidden_at is null
      join public.profiles author on author.id = p.author_id and author.deleted_at is null and author.suspended_at is null
      left join boosts b on b.person = p.author_id
    )
    select s.id, s.score, as_of from scored s
    where after_score is null or (s.score, s.id) < (after_score, after_id)
    order by s.score desc, s.id desc
    limit 10;
end;
$$;

-- For the app: tells a suspended person why they cannot get in.
create function public.my_account_suspended_at()
returns timestamptz
language sql
stable
security definer
set search_path = ''
as $$ select suspended_at from public.profiles where id = (select auth.uid()); $$;

-------------------------------------------------------------------------------
-- Moderation (8.2)
-------------------------------------------------------------------------------
alter table public.reports
  add column resolved_at timestamptz,
  add column resolution text check (resolution in ('removed', 'warned', 'dismissed')),
  add column resolved_by uuid references public.profiles (id) on delete set null;

create index reports_open_idx on public.reports (subject_type, subject_id) where resolved_at is null;

-- A confirmed violation (removed or warned), for the three-strikes rule.
create table public.account_strikes (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles (id) on delete cascade,
  subject_type text not null,
  subject_id uuid not null,
  action text not null check (action in ('removed', 'warned')),
  moderator_id uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now()
);

create index account_strikes_user_idx on public.account_strikes (user_id);
alter table public.account_strikes enable row level security;
revoke all on public.account_strikes from anon, authenticated;

-- Who wrote a reported item, and what it says (for a chat message, only that one message).
create function private.reported_item(subject_type text, subject_id uuid)
returns table (author_id uuid, content text)
language sql
stable
security definer
set search_path = ''
as $$
  select author_id, body from public.posts where subject_type = 'post' and id = subject_id
  union all
  select author_id, body from public.post_comments where subject_type = 'comment' and id = subject_id
  union all
  (select sender_id, coalesce(body, '[' || kind || ']') from public.messages
   where subject_type = 'message' and id = subject_id order by created_at desc limit 1);
$$;

-- Hides or shows a reported item.
create function private.set_item_hidden(subject_type text, subject_id uuid, reason text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  case subject_type
    when 'post' then
      update public.posts set hidden_at = case when reason is null then null else now() end, hidden_reason = reason where id = subject_id;
    when 'comment' then
      update public.post_comments set hidden_at = case when reason is null then null else now() end, hidden_reason = reason where id = subject_id;
    when 'message' then
      update public.messages set hidden_at = case when reason is null then null else now() end, hidden_reason = reason where id = subject_id;
  end case;
end;
$$;

-- Automatic hold: an item reported by 3 different people is hidden until a moderator decides.
create function private.hold_after_repeated_reports()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select count(*) from public.reports r
      where r.subject_type = new.subject_type and r.subject_id = new.subject_id and r.resolved_at is null) >= 3 then
    case new.subject_type
      when 'post' then
        update public.posts set hidden_at = now(), hidden_reason = 'held' where id = new.subject_id and hidden_at is null;
      when 'comment' then
        update public.post_comments set hidden_at = now(), hidden_reason = 'held' where id = new.subject_id and hidden_at is null;
      when 'message' then
        update public.messages set hidden_at = now(), hidden_reason = 'held' where id = new.subject_id and hidden_at is null;
    end case;
  end if;
  return null;
end;
$$;

create trigger reports_hold_after_repeated after insert on public.reports
  for each row execute function private.hold_after_repeated_reports();

revoke execute on function private.reported_item (text, uuid), private.set_item_hidden (text, uuid, text),
  private.hold_after_repeated_reports () from public;

-- Open reports, one row per reported item, most reported first (up to 50; moderators clear the top).
create function public.moderation_queue()
returns table (
  subject_type text,
  subject_id uuid,
  report_count bigint,
  reasons text[],
  first_reported_at timestamptz,
  author_id uuid,
  author_name text,
  content text,
  held boolean
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform private.require_staff(array['moderator', 'admin']);
  return query
    select r.subject_type, r.subject_id, count(*), array_agg(distinct r.reason), min(r.created_at),
      item.author_id, p.full_name, item.content,
      exists (
        select 1 from public.posts x where r.subject_type = 'post' and x.id = r.subject_id and x.hidden_reason = 'held'
        union all
        select 1 from public.post_comments x where r.subject_type = 'comment' and x.id = r.subject_id and x.hidden_reason = 'held'
        union all
        select 1 from public.messages x where r.subject_type = 'message' and x.id = r.subject_id and x.hidden_reason = 'held'
      )
    from public.reports r
    cross join lateral private.reported_item(r.subject_type, r.subject_id) item
    left join public.profiles p on p.id = item.author_id
    where r.resolved_at is null
    group by r.subject_type, r.subject_id, item.author_id, p.full_name, item.content
    order by count(*) desc, min(r.created_at)
    limit 50;
end;
$$;

-- Decides every open report on an item: 'remove' takes it down, 'warn' keeps it up, both count as a confirmed
-- violation (strike) and tell the author; 'dismiss' finds nothing wrong and releases a hold. A third strike suspends
-- the account and signs it out everywhere.
create function public.resolve_reports(subject_type text, subject_id uuid, action text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := private.require_staff(array['moderator', 'admin']);
  author uuid;
  outcome text := case action when 'remove' then 'removed' when 'warn' then 'warned' when 'dismiss' then 'dismissed' end;
begin
  if outcome is null then
    raise exception 'invalid_action';
  end if;
  select item.author_id into author from private.reported_item(subject_type, subject_id) item;
  if author is null then
    raise exception 'item_not_found';
  end if;
  perform private.set_item_hidden(subject_type, subject_id, case when action = 'remove' then 'removed' end);
  update public.reports r set resolved_at = now(), resolution = outcome, resolved_by = me
  where r.subject_type = resolve_reports.subject_type and r.subject_id = resolve_reports.subject_id and r.resolved_at is null;
  if action <> 'dismiss' then
    insert into public.account_strikes (user_id, subject_type, subject_id, action, moderator_id)
      values (author, subject_type, subject_id, outcome, me);
    perform private.notify(author, case when action = 'remove' then 'content_removed' else 'moderation_warning' end,
      jsonb_build_object('subject_type', subject_type), null, subject_id);
    if (select count(*) from public.account_strikes where user_id = author) >= 3 then
      update public.profiles set suspended_at = now() where id = author and suspended_at is null;
      -- Signed out everywhere, and Supabase Auth refuses new sign-ins and token refreshes for good.
      delete from auth.sessions where user_id = author;
      update auth.users set banned_until = 'infinity' where id = author;
      perform private.audit('account.suspend', 'profiles', author::text, jsonb_build_object('strikes', 3));
    end if;
  end if;
  perform private.audit('report.' || outcome, subject_type, subject_id::text, jsonb_build_object('author', author));
end;
$$;

-------------------------------------------------------------------------------
-- RERA verification review (8.3)
-------------------------------------------------------------------------------
create function public.verification_queue()
returns table (request_id bigint, user_id uuid, full_name text, rera_number text, certificate_path text, requested_at timestamptz)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform private.require_staff(array['verifier', 'admin']);
  return query
    select v.id, v.user_id, p.full_name, v.rera_number, v.certificate_path, v.created_at
    from public.verification_requests v
    join public.profiles p on p.id = v.user_id and p.deleted_at is null
    where v.status = 'pending'
    order by v.created_at
    limit 50;
end;
$$;

-- Verifiers open the certificates they review.
create policy "Verifiers see RERA certificates"
  on storage.objects for select to authenticated
  using (bucket_id = 'rera-certificates' and private.staff_role() in ('verifier', 'admin'));

-- Approves (the tick shows everywhere) or rejects with a reason the person sees, so they can fix it and send again.
create function public.review_verification(request_id bigint, approve boolean, reason text default null)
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

revoke execute on function public.my_staff_role (), public.set_staff_role (uuid, text), public.my_account_suspended_at (),
  public.moderation_queue (), public.resolve_reports (text, uuid, text), public.verification_queue (),
  public.review_verification (bigint, boolean, text)
  from public, anon;
grant execute on function public.my_staff_role (), public.set_staff_role (uuid, text), public.my_account_suspended_at (),
  public.moderation_queue (), public.resolve_reports (text, uuid, text), public.verification_queue (),
  public.review_verification (bigint, boolean, text)
  to authenticated;
