-- Staff panel hardening (security review of the web panel): staff sign-in attempts are limited per network address
-- and per phone, by the web server only; applicants cannot see which verifier reviewed them; a verifier cannot
-- approve their own request.
begin;
create extension if not exists pgtap with schema extensions;
select plan(9);

-- Sign-in limits: 10 tries per phone and 20 per network address in 10 minutes.
select is((select bool_and(public.allow_staff_sign_in('203.0.113.7', '+919999900001')) from generate_series(1, 10)), true,
  'ten tries for one phone are allowed');
select is(public.allow_staff_sign_in('203.0.113.7', '+919999900001'), false, 'the eleventh try for that phone is refused');
select is((select bool_and(public.allow_staff_sign_in('203.0.113.7', null)) from generate_series(1, 10)), true,
  'the same address may still try other numbers, up to twenty counted tries');
select is(public.allow_staff_sign_in('203.0.113.7', '+919999900002'), false, 'the next try from that address is refused');
select is(public.allow_staff_sign_in('198.51.100.9', '+919999900002'), true, 'other addresses are not affected');
set local role authenticated;
select throws_ok($$select public.allow_staff_sign_in('203.0.113.8', null)$$, '42501', null,
  'only the web server can count tries (nobody can lock out someone else''s address)');
reset role;

insert into auth.users (id, phone, aud, role)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, '9100000000' || n, 'authenticated', 'authenticated'
  from generate_series(1, 2) n;
insert into public.profiles (id, full_name, city, confirmed_adult)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, 'Person ' || n, 'jaipur', true
  from generate_series(1, 2) n;
-- Person 1 is a verifier; both ask for the tick.
insert into public.staff_members (user_id, role) values ('a0000000-0000-0000-0000-000000000001', 'verifier');
insert into public.verification_requests (id, user_id, rera_number, certificate_path) overriding system value values
  (900, 'a0000000-0000-0000-0000-000000000001', 'RAJ/A/2024/1111', 'a0000000-0000-0000-0000-000000000001/rera.jpg'),
  (901, 'a0000000-0000-0000-0000-000000000002', 'RAJ/A/2024/2222', 'a0000000-0000-0000-0000-000000000002/rera.jpg');

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select throws_ok($$select public.review_verification(900, true)$$, 'P0001', 'admin_needed',
  'a verifier cannot approve their own request');
select public.review_verification(901, false, 'Blurred photo');

set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select throws_ok($$select reviewed_by from public.verification_requests$$, '42501', null,
  'an applicant cannot see which verifier reviewed them');
select is(public.export_my_data() -> 'verification_requests' -> 0 -> 'reviewed_by', null, '... not even in their data export');

select * from finish();
rollback;
