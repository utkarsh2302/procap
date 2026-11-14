-- Public web profiles: nothing is public until the person turns it on; then only the allowed fields; deleted accounts
-- disappear; only public profiles' photos open without signing in.
begin;
create extension if not exists pgtap with schema extensions;
select plan(9);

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
select is((select count(*) from public.public_profile('ashack23')), 0::bigint, 'nothing is public until the person turns it on');

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select lives_ok($$update public.profiles set show_on_web = true where id = 'a0000000-0000-0000-0000-000000000001'$$,
  'Asha turns her web profile on');
update public.profiles set show_on_web = true where id = 'b0000000-0000-0000-0000-000000000002';
reset role;
select is((select show_on_web from public.profiles where id = 'b0000000-0000-0000-0000-000000000002'), false,
  '... and cannot turn on anyone else''s');

set local role anon;
select results_eq(
  $$select full_name, city, company_name, verified from public.public_profile('ashack23')$$,
  $$values ('Asha', 'jaipur', 'Shree Homes', true)$$,
  'anyone with the link sees the allowed fields and the verified tick'
);
select is((select count(*) from public.public_profile('rvwx4567')), 0::bigint, 'a profile not shown on the web stays hidden');
select throws_ok($$select phone from auth.users$$, '42501', null, 'the phone number is never reachable');
select is((select count(*) from storage.objects where bucket_id = 'avatars'), 1::bigint,
  'only the public profile''s photo opens without signing in');

reset role;
update public.profiles set deleted_at = now() where id = 'a0000000-0000-0000-0000-000000000001';
set local role anon;
select is((select count(*) from public.public_profile('ashack23')), 0::bigint, 'a deleted account''s page disappears');
select is((select count(*) from storage.objects where bucket_id = 'avatars'), 0::bigint, '... and so does its photo');

select * from finish();
rollback;
