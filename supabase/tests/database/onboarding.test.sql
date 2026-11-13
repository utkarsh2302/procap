-- 18+ confirmation and profile photo access.
begin;
create extension if not exists pgtap with schema extensions;
select plan(7);

insert into auth.users (id, phone, aud, role) values
  ('a0000000-0000-0000-0000-000000000001', '910000000001', 'authenticated', 'authenticated'),
  ('b0000000-0000-0000-0000-000000000002', '910000000002', 'authenticated', 'authenticated');

-- Both signed in on their own phones, which creating a profile requires.
insert into public.devices (device_id, user_id, platform) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'a0000000-0000-0000-0000-000000000001', 'android'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'b0000000-0000-0000-0000-000000000002', 'android');

insert into public.consents (user_id, kind, granted, notice_version) values
  ('a0000000-0000-0000-0000-000000000001', 'core', true, '2026-11-14');

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';

select throws_ok(
  $$insert into public.profiles (id, full_name, city) values ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur')$$,
  '23514', null,
  'a profile cannot be created without confirming the person is 18 or older'
);
select lives_ok(
  $$insert into public.profiles (id, full_name, city, confirmed_adult) values ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur', true)$$,
  'a profile is created once the person confirms they are 18 or older'
);
select lives_ok(
  $$insert into storage.objects (bucket_id, name) values ('avatars', 'a0000000-0000-0000-0000-000000000001/avatar.jpg')$$,
  'a person uploads a photo into their own folder'
);
select throws_ok(
  $$insert into storage.objects (bucket_id, name) values ('avatars', 'b0000000-0000-0000-0000-000000000002/avatar.jpg')$$,
  '42501', null,
  'a person cannot upload into someone else''s folder'
);

set local request.jwt.claims = '{"sub": "b0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select is(
  (select count(*) from storage.objects where bucket_id = 'avatars' and name = 'a0000000-0000-0000-0000-000000000001/avatar.jpg'),
  1::bigint,
  'signed-in people can see someone else''s profile photo'
);
-- Storage blocks direct deletes in SQL (they go through the Storage API), so check the delete rule itself.
reset role;
select is(
  (select qual from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'People remove their own profile photo'),
  '((bucket_id = ''avatars''::text) AND ((storage.foldername(name))[1] = (( SELECT auth.uid() AS uid))::text))',
  'a person can remove only photos in their own folder'
);

reset role;
set local role anon;
select is((select count(*) from storage.objects where bucket_id = 'avatars'), 0::bigint, 'anonymous visitors see no profile photos');

select * from finish();
rollback;
