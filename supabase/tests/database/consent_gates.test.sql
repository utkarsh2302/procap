-- Each use of personal data checks the person's current consent first.
begin;
create extension if not exists pgtap with schema extensions;
select plan(8);

insert into auth.users (id, phone, aud, role) values
  ('a0000000-0000-0000-0000-000000000001', '910000000001', 'authenticated', 'authenticated'),
  ('b0000000-0000-0000-0000-000000000002', '910000000002', 'authenticated', 'authenticated');

-- Both signed in on their own phones, which creating a profile requires.
insert into public.devices (device_id, user_id, platform) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'a0000000-0000-0000-0000-000000000001', 'android'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'b0000000-0000-0000-0000-000000000002', 'android');

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';

select throws_ok(
  $$insert into public.profiles (id, full_name, city, confirmed_adult) values ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur', true)$$,
  '42501', null,
  'no profile is stored before the person agrees to the core notice'
);
select throws_ok(
  $$insert into public.events (name) values ('post_viewed')$$,
  '42501', null,
  'no activity is logged without consent to a personalised feed'
);

insert into public.consents (kind, granted, notice_version) values
  ('core', true, '2026-11-14'), ('personalised_feed', true, '2026-11-14'), ('personalised_feed', false, '2026-11-14');

reset role;
delete from public.devices where user_id = 'a0000000-0000-0000-0000-000000000001';
set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select throws_ok(
  $$insert into public.profiles (id, full_name, city, confirmed_adult) values ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur', true)$$,
  '42501', null,
  'no profile is created from a phone that was never registered (one phone, one account)'
);
select public.register_device('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'android');
select lives_ok(
  $$insert into public.profiles (id, full_name, city, confirmed_adult) values ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur', true)$$,
  'after agreeing to the core notice, from a registered phone, the profile is stored'
);
select throws_ok(
  $$insert into public.events (name) values ('post_viewed')$$,
  '42501', null,
  'turning the personalised feed off stops activity logging at once'
);
select results_eq(
  $$select kind, granted from public.my_consents order by kind$$,
  $$values ('core'::text, true), ('personalised_feed'::text, false)$$,
  'my_consents shows the latest choice for each kind'
);

set local request.jwt.claims = '{"sub": "b0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select is((select count(*) from public.my_consents), 0::bigint, 'my_consents shows only the signed-in person''s choices');

reset role;
set local role anon;
select throws_ok($$select count(*) from public.my_consents$$, '42501', null, 'anonymous visitors cannot read consents');

select * from finish();
rollback;
