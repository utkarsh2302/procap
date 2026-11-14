-- Public web profiles: nothing is public until the person gives the consent; then only the allowed fields; deleted
-- accounts disappear; visitors can never list photos; nobody can point their profile at someone else's photo.
begin;
create extension if not exists pgtap with schema extensions;
select plan(10);

insert into auth.users (id, phone, aud, role) values
  ('a0000000-0000-0000-0000-000000000001', '910000000001', 'authenticated', 'authenticated'),
  ('b0000000-0000-0000-0000-000000000002', '910000000002', 'authenticated', 'authenticated');
insert into public.profiles (id, full_name, city, company_name, avatar_path, confirmed_adult, share_code) values
  ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur', 'Shree Homes', 'a0000000-0000-0000-0000-000000000001/photo.jpg', true, 'ashack23'),
  ('b0000000-0000-0000-0000-000000000002', 'Ravi', 'jaipur', null, 'b0000000-0000-0000-0000-000000000002/photo.jpg', true, 'rvwx4567');
insert into storage.objects (bucket_id, name) values
  ('avatars', 'a0000000-0000-0000-0000-000000000001/photo.jpg'),
  ('avatars', 'b0000000-0000-0000-0000-000000000002/photo.jpg');
insert into public.verification_requests (user_id, rera_number, certificate_path, status)
  values ('a0000000-0000-0000-0000-000000000001', 'RAJ/A/2024/1234', 'a0000000-0000-0000-0000-000000000001/rera.pdf', 'approved');

set local role anon;
select is((select count(*) from public.public_profile('ashack23')), 0::bigint, 'nothing is public until the person agrees');

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select lives_ok($$insert into public.consents (kind, granted, notice_version) values ('public_web_profile', true, '2026-11-15')$$,
  'Asha turns her web profile on (a dated consent record)');
select throws_ok($$update public.profiles set avatar_path = 'b0000000-0000-0000-0000-000000000002/photo.jpg' where id = 'a0000000-0000-0000-0000-000000000001'$$,
  '23514', null, 'nobody points their profile at someone else''s photo');

set local role anon;
select results_eq(
  $$select full_name, city, company_name, verified from public.public_profile('ashack23')$$,
  $$values ('Asha', 'jaipur', 'Shree Homes', true)$$,
  'anyone with the link sees the allowed fields and the verified tick'
);
select is((select count(*) from public.public_profile('rvwx4567')), 0::bigint, 'a profile without the consent stays hidden');
select throws_ok($$select phone from auth.users$$, '42501', null, 'the phone number is never reachable');
select is((select count(*) from storage.objects), 0::bigint, 'visitors cannot list or open any stored photo');

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
insert into public.consents (kind, granted, notice_version) values ('public_web_profile', false, '2026-11-15');
set local role anon;
select is((select count(*) from public.public_profile('ashack23')), 0::bigint, 'turning it off hides the page at once in the database');

reset role;
insert into public.consents (user_id, kind, granted, notice_version) values ('a0000000-0000-0000-0000-000000000001', 'public_web_profile', true, '2026-11-15');
update public.profiles set deleted_at = now() where id = 'a0000000-0000-0000-0000-000000000001';
set local role anon;
select is((select count(*) from public.public_profile('ashack23')), 0::bigint, 'a deleted account''s page disappears');
select is(has_schema_privilege('anon', 'private', 'usage'), false, 'visitors have no way into the private schema');

select * from finish();
rollback;
