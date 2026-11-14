-- Invites: saved once, from a real share code, only in the new person's first week, never for oneself; people see
-- only invites they are part of.
begin;
create extension if not exists pgtap with schema extensions;
select plan(7);

insert into auth.users (id, phone, aud, role) values
  ('a0000000-0000-0000-0000-000000000001', '910000000001', 'authenticated', 'authenticated'),
  ('b0000000-0000-0000-0000-000000000002', '910000000002', 'authenticated', 'authenticated'),
  ('c0000000-0000-0000-0000-000000000003', '910000000003', 'authenticated', 'authenticated'),
  ('d0000000-0000-0000-0000-000000000004', '910000000004', 'authenticated', 'authenticated');
insert into public.profiles (id, full_name, city, confirmed_adult, share_code, created_at) values
  ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur', true, 'ashack23', now() - interval '1 year'),
  ('b0000000-0000-0000-0000-000000000002', 'Ravi', 'jaipur', true, 'rvwx4567', now()),
  ('c0000000-0000-0000-0000-000000000003', 'Neha', 'jaipur', true, 'nhab2345', now() - interval '30 days'),
  ('d0000000-0000-0000-0000-000000000004', 'Pooja', 'jaipur', true, 'pjab2345', now());

set local role authenticated;
set local request.jwt.claims = '{"sub": "b0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select is(public.record_invite('ashack23'), true, 'a new person records who invited them');
select is(public.record_invite('pjab2345'), false, '... only once');
select is(public.record_invite('rvwx4567'), false, 'nobody invites themselves');

set local request.jwt.claims = '{"sub": "c0000000-0000-0000-0000-000000000003", "role": "authenticated"}';
select is(public.record_invite('ashack23'), false, 'an invite cannot be added after the first week');

set local request.jwt.claims = '{"sub": "d0000000-0000-0000-0000-000000000004", "role": "authenticated"}';
select is(public.record_invite('zzzz9999'), false, 'a made-up code records nothing');
select is((select count(*) from public.invites), 0::bigint, 'people see only invites they are part of');

set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select results_eq($$select invitee_id::text from public.invites$$, $$values ('b0000000-0000-0000-0000-000000000002')$$,
  'the inviter sees whom they invited');

select * from finish();
rollback;
