-- The viral dashboard's numbers: shares, people who shared and people who joined through a link, per week (Monday,
-- India time) and city, match the raw events and invites; only admins read them.
begin;
create extension if not exists pgtap with schema extensions;
select plan(5);

insert into auth.users (id, phone, aud, role)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, '9100000000' || n, 'authenticated', 'authenticated'
  from generate_series(1, 6) n;
insert into public.profiles (id, full_name, city, confirmed_adult) values
  ('a0000000-0000-0000-0000-000000000001', 'Admin', 'jaipur', true),
  ('a0000000-0000-0000-0000-000000000002', 'Sharer Jaipur', 'jaipur', true),
  ('a0000000-0000-0000-0000-000000000003', 'Sharer Kota', 'kota', true),
  ('a0000000-0000-0000-0000-000000000004', 'Joined 1', 'jaipur', true),
  ('a0000000-0000-0000-0000-000000000005', 'Joined 2', 'jaipur', true),
  ('a0000000-0000-0000-0000-000000000006', 'Moderator', 'jaipur', true);
insert into public.staff_members (user_id, role) values
  ('a0000000-0000-0000-0000-000000000001', 'admin'),
  ('a0000000-0000-0000-0000-000000000006', 'moderator');

-- A test week starting Monday 2 November 2026 (India time): Jaipur shares 3 times, Kota once; two people join through
-- the Jaipur sharer's link. One share a minute before the week began (Sunday 23:59 India time) belongs to the week before.
insert into public.events (user_id, name, occurred_at) values
  ('a0000000-0000-0000-0000-000000000002', 'share', '2026-11-02 00:00:00+05:30'),
  ('a0000000-0000-0000-0000-000000000002', 'share', '2026-11-04 12:00:00+05:30'),
  ('a0000000-0000-0000-0000-000000000002', 'share', '2026-11-08 23:59:00+05:30'),
  ('a0000000-0000-0000-0000-000000000003', 'share', '2026-11-05 09:00:00+05:30'),
  ('a0000000-0000-0000-0000-000000000003', 'share', '2026-11-01 23:59:00+05:30'),
  ('a0000000-0000-0000-0000-000000000002', 'post_view', '2026-11-04 12:00:00+05:30');
insert into public.invites (invitee_id, inviter_id, created_at) values
  ('a0000000-0000-0000-0000-000000000004', 'a0000000-0000-0000-0000-000000000002', '2026-11-03 10:00:00+05:30'),
  ('a0000000-0000-0000-0000-000000000005', 'a0000000-0000-0000-0000-000000000002', '2026-11-06 10:00:00+05:30');

select private.refresh_viral_weekly('2026-10-26');
select lives_ok($$select private.refresh_viral_weekly('2026-10-26')$$, 'refreshing again is safe (it replaces the weeks)');

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select results_eq(
  $$select city, shares, sharers, invited_joins from public.viral_weekly where week = '2026-11-02' order by city$$,
  $$values ('jaipur', 3, 1, 2), ('kota', 1, 1, 0)$$,
  'the test week''s numbers match the raw rows, by city'
);
select results_eq(
  $$select city, shares from public.viral_weekly where week = '2026-10-26'$$,
  $$values ('kota', 1)$$,
  'weeks start on Monday, India time'
);

set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000006", "role": "authenticated"}';
select is((select count(*) from public.viral_weekly), 0::bigint, 'a moderator cannot read the viral numbers');
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select is((select count(*) from public.viral_weekly), 0::bigint, 'nor can anyone else');

select * from finish();
rollback;
