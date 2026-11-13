-- Skills, education and experience: valid values save, bad ones are refused, and only the owner edits them.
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
insert into public.consents (user_id, kind, granted, notice_version) values
  ('a0000000-0000-0000-0000-000000000001', 'core', true, '2026-11-14');
insert into public.profiles (id, full_name, city, confirmed_adult) values
  ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur', true);

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';

select lives_ok(
  $$update public.profiles set skills = array['Plots', 'Home loans'], education = 'B.Com', experience_years = 6
    where id = 'a0000000-0000-0000-0000-000000000001'$$,
  'a person can add skills, education and experience'
);
select throws_ok(
  $$update public.profiles set skills = array_fill('x'::text, array[11]) where id = 'a0000000-0000-0000-0000-000000000001'$$,
  '23514', null,
  'at most 10 skills'
);
select throws_ok(
  $$update public.profiles set skills = array['   '] where id = 'a0000000-0000-0000-0000-000000000001'$$,
  '23514', null,
  'a skill cannot be blank'
);
select throws_ok(
  $$update public.profiles set skills = array['Plots', null] where id = 'a0000000-0000-0000-0000-000000000001'$$,
  '23514', null,
  'a skill cannot be empty (NULL)'
);
select throws_ok(
  $$update public.profiles set skills = array[repeat('x', 41)] where id = 'a0000000-0000-0000-0000-000000000001'$$,
  '23514', null,
  'a skill is at most 40 characters'
);
select throws_ok(
  $$update public.profiles set experience_years = 61 where id = 'a0000000-0000-0000-0000-000000000001'$$,
  '23514', null,
  'experience is between 0 and 60 years'
);

set local request.jwt.claims = '{"sub": "b0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
with changed as (update public.profiles set skills = array['Hacked'] where id = 'a0000000-0000-0000-0000-000000000001' returning 1)
select is(count(*), 0::bigint, 'a person cannot edit someone else''s details') from changed;
select results_eq(
  $$select skills, education, experience_years from public.profiles where id = 'a0000000-0000-0000-0000-000000000001'$$,
  $$values (array['Plots', 'Home loans']::text[], 'B.Com'::text, 6::smallint)$$,
  'other signed-in people see the details'
);

select * from finish();
rollback;
