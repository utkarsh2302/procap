-- Group membership rows: a group's members see who is in it (not who was removed); people outside the group, and
-- people signed out, see nobody; nobody writes membership rows directly (only through the group functions).
begin;
create extension if not exists pgtap with schema extensions;
select plan(7);

insert into auth.users (id, phone, aud, role)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, '9100000000' || n, 'authenticated', 'authenticated'
  from generate_series(1, 4) n;
insert into public.profiles (id, full_name, city, confirmed_adult)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, 'Person ' || n, 'jaipur', true
  from generate_series(1, 4) n;
-- Person 1 runs the group; 2 is a member; 3 was removed; 4 is outside.
insert into public.community_groups (id, name, city, created_by) values
  ('d0000000-0000-0000-0000-000000000001', 'Jaipur plots', 'jaipur', 'a0000000-0000-0000-0000-000000000001');
insert into public.community_group_members (group_id, user_id, role) values
  ('d0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', 'admin'),
  ('d0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000002', 'member'),
  ('d0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000003', 'removed');

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select results_eq($$select user_id::text from public.community_group_members order by user_id$$,
  $$values ('a0000000-0000-0000-0000-000000000001'), ('a0000000-0000-0000-0000-000000000002')$$,
  'a member sees the group''s members, not the removed one');
select throws_ok($$insert into public.community_group_members (group_id, user_id, role) values
    ('d0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000004', 'admin')$$,
  '42501', null, 'members cannot add people directly');
select throws_ok($$update public.community_group_members set role = 'admin'$$, '42501', null, 'members cannot make themselves admin');
select throws_ok($$delete from public.community_group_members$$, '42501', null, 'members cannot remove people directly');

set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000003", "role": "authenticated"}';
select results_eq($$select role from public.community_group_members$$, $$values ('removed')$$,
  'a removed person sees only their own row (so the app can say they were removed)');

set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000004", "role": "authenticated"}';
select is((select count(*) from public.community_group_members), 0::bigint, 'people outside the group see nobody');
set local role anon;
select is((select count(*) from public.community_group_members), 0::bigint, 'people signed out see nobody');

select * from finish();
rollback;
