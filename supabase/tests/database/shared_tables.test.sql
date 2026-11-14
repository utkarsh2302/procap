-- Access rules for the shared tables, checked as real signed-in people (Asha and Bilal) and as an anonymous visitor.
begin;
create extension if not exists pgtap with schema extensions;
select plan(34);

insert into auth.users (id, phone, aud, role) values
  ('a0000000-0000-0000-0000-000000000001', '910000000001', 'authenticated', 'authenticated'),
  ('b0000000-0000-0000-0000-000000000002', '910000000002', 'authenticated', 'authenticated');

-- Both signed in on their own phones, which creating a profile requires.
insert into public.devices (device_id, user_id, platform) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'a0000000-0000-0000-0000-000000000001', 'android'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'b0000000-0000-0000-0000-000000000002', 'android');

-- Both have agreed to the core notice, which creating a profile requires (consent tests cover that rule).
insert into public.consents (user_id, kind, granted, notice_version) values
  ('a0000000-0000-0000-0000-000000000001', 'core', true, '2026-11-14'),
  ('b0000000-0000-0000-0000-000000000002', 'core', true, '2026-11-14');

-- Guards that hold for every table, now and in the future.
select is(
  (select count(*) from pg_class c join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relkind in ('r', 'p') and not c.relrowsecurity),
  0::bigint,
  'every table in the public schema has row-level security'
);
select is(
  (select count(*) from pg_inherits i join pg_class c on c.oid = i.inhrelid join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public'),
  0::bigint,
  'no table partitions sit in the public schema, where the API could reach them'
);

------------------------------------------------------------------------------- profiles
set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';

select lives_ok(
  $$insert into public.profiles (id, full_name, city, confirmed_adult) values ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur', true)$$,
  'a person can create their own profile'
);
select throws_ok(
  $$insert into public.profiles (id, full_name, city, confirmed_adult) values ('b0000000-0000-0000-0000-000000000002', 'Fake Bilal', 'jaipur', true)$$,
  '42501', null,
  'a person cannot create a profile for someone else'
);
select lives_ok(
  $$update public.profiles set full_name = 'Asha Sharma' where id = 'a0000000-0000-0000-0000-000000000001'$$,
  'a person can edit their own profile'
);
select throws_ok(
  $$update public.profiles set deleted_at = now() where id = 'a0000000-0000-0000-0000-000000000001'$$,
  '42501', null,
  'a person cannot set system fields such as deleted_at'
);
select throws_ok(
  $$insert into public.profiles (id, full_name, city, confirmed_adult) values ('a0000000-0000-0000-0000-000000000001', 'Asha', 'Jaipur City!', true)$$,
  '23514', null,
  'city must be a lower-case city code'
);
select throws_ok(
  $$insert into public.profiles (id, full_name, city, confirmed_adult) values ('a0000000-0000-0000-0000-000000000001', 'A' || repeat(' ', 100), 'jaipur', true)$$,
  '23514', null,
  'a name cannot hide extra length in trailing spaces'
);

set local request.jwt.claims = '{"sub": "b0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select lives_ok(
  $$insert into public.profiles (id, full_name, city, confirmed_adult) values ('b0000000-0000-0000-0000-000000000002', 'Bilal', 'jaipur', true)$$,
  'a second person creates their profile'
);
select is(
  (select full_name from public.profiles where id = 'a0000000-0000-0000-0000-000000000001'),
  'Asha Sharma',
  'signed-in people can see other profiles'
);
with changed as (update public.profiles set full_name = 'Hacked' where id = 'a0000000-0000-0000-0000-000000000001' returning 1)
select is(count(*), 0::bigint, 'a person cannot edit someone else''s profile') from changed;

select throws_ok(
  $$select preferred_language from public.profiles where id = 'a0000000-0000-0000-0000-000000000001'$$,
  '42501', null,
  'private profile columns cannot be read through the API'
);

reset role;
set local role anon;
select is((select count(*) from public.profiles), 0::bigint, 'anonymous visitors see no profiles');

------------------------------------------------------------------------------- consents
reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';

select lives_ok(
  $$insert into public.consents (kind, granted, notice_version) values
      ('core', true, '2026-11-14'), ('location', true, '2026-11-14'), ('personalised_feed', true, '2026-11-14')$$,
  'a person records their own consent choices'
);
select lives_ok(
  $$insert into public.consents (kind, granted, notice_version) values ('location', false, '2026-11-14')$$,
  'a person can change their mind by adding a new choice'
);
select throws_ok(
  $$insert into public.consents (user_id, kind, granted, notice_version) values ('b0000000-0000-0000-0000-000000000002', 'core', true, '2026-11-14')$$,
  '42501', null,
  'the person a consent belongs to cannot be supplied by the app'
);
select throws_ok(
  $$update public.consents set granted = true where kind = 'location'$$,
  '42501', null,
  'consent history cannot be edited'
);
select throws_ok(
  $$insert into public.consents (kind, granted, notice_version) values ('sell_my_data', true, '2026-11-14')$$,
  '23514', null,
  'only the known consent kinds can be recorded'
);
select ok(not private.has_consent('a0000000-0000-0000-0000-000000000001', 'location'), 'the latest choice wins: location was turned off');
select ok(private.has_consent('a0000000-0000-0000-0000-000000000001', 'personalised_feed'), 'a granted consent reads as granted');
select ok(not private.has_consent('a0000000-0000-0000-0000-000000000001', 'chat_analysis'), 'a consent never given reads as not granted');

set local request.jwt.claims = '{"sub": "b0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select is(
  (select count(*) from public.consents where user_id = 'a0000000-0000-0000-0000-000000000001'),
  0::bigint,
  'a person cannot see someone else''s consent history'
);

------------------------------------------------------------------------------- events
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select lives_ok(
  $$insert into public.events (name, subject_type, properties) values ('post_viewed', 'post', '{"seconds": 4}')$$,
  'a person logs their own event'
);
select throws_ok(
  $$insert into public.events (user_id, name) values ('b0000000-0000-0000-0000-000000000002', 'post_viewed')$$,
  '42501', null,
  'the person an event belongs to cannot be supplied by the app'
);
select throws_ok($$select count(*) from public.events$$, '42501', null, 'people cannot read the events log');

reset role;
select is((select count(*) from private.events_default), 0::bigint, 'new events land in a monthly partition, not the default one');

------------------------------------------------------------------------------- notifications
insert into public.notifications (user_id, kind) values
  ('a0000000-0000-0000-0000-000000000001', 'post_liked'),
  ('b0000000-0000-0000-0000-000000000002', 'post_liked');

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select is((select count(*) from public.notifications), 1::bigint, 'a person sees only their own notifications');
with changed as (update public.notifications set read_at = now() returning 1)
select is(count(*), 1::bigint, 'a person can mark only their own notifications as read') from changed;
select throws_ok($$update public.notifications set payload = '{"x": 1}'$$, '42501', null, 'a person cannot change what a notification says');

------------------------------------------------------------------------------- policies behind the column grants
-- The column grants above already stop the app supplying user_id; these check the second lock, the policy itself.
reset role;
select is(
  (select with_check from pg_policies where tablename = 'consents' and cmd = 'INSERT'),
  '(user_id = ( SELECT auth.uid() AS uid))',
  'the consent insert policy only accepts rows for the signed-in person'
);
select is(
  (select with_check from pg_policies where tablename = 'events' and cmd = 'INSERT'),
  '((user_id = ( SELECT auth.uid() AS uid)) AND private.has_consent(( SELECT auth.uid() AS uid), ''personalised_feed''::text))',
  'the event insert policy only accepts rows for the signed-in person'
);
set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';

------------------------------------------------------------------------------- audit log and soft delete
select throws_ok($$select count(*) from public.audit_log$$, '42501', null, 'people cannot read the audit log');

reset role;
update public.profiles set deleted_at = now() where id = 'a0000000-0000-0000-0000-000000000001';
set local role authenticated;
set local request.jwt.claims = '{"sub": "b0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select is(
  (select count(*) from public.profiles where id = 'a0000000-0000-0000-0000-000000000001'),
  0::bigint,
  'a deleted account disappears from everyone''s view at once'
);

select is(
  (select count(*) from information_schema.role_table_grants
   where table_schema = 'public' and privilege_type = 'TRUNCATE' and grantee in ('anon', 'authenticated')),
  0::bigint, 'nobody outside the server can empty a table (no TRUNCATE right)');

select * from finish();
rollback;
