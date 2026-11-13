-- Consent (plan Task 1.3): each use of personal data checks the person's current choice first.

-- The signed-in person's current choice per consent kind (latest row wins).
-- security_invoker: runs with the caller's rights, so consents' row-level security still applies.
create view public.my_consents with (security_invoker = true) as
  select distinct on (c.kind) c.kind, c.granted, c.notice_version, c.created_at
  from public.consents c
  where c.user_id = (select auth.uid())
  order by c.kind, c.created_at desc, c.id desc;

revoke all on public.my_consents from anon;
grant select on public.my_consents to authenticated;

-- No profile data is stored before the person agrees to the core notice (DPDP: notice and consent first).
drop policy "People create their own profile" on public.profiles;
create policy "People create their own profile after agreeing to the core notice"
  on public.profiles for insert to authenticated
  with check (id = (select auth.uid()) and private.has_consent((select auth.uid()), 'core'));

-- Views, likes, shares and skips are logged only for people who allowed a personalised feed (PRD consent table).
drop policy "People log their own events" on public.events;
create policy "People log their own events if they allowed a personalised feed"
  on public.events for insert to authenticated
  with check (user_id = (select auth.uid()) and private.has_consent((select auth.uid()), 'personalised_feed'));
