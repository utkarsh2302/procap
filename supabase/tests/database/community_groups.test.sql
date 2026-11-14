-- Groups: anyone joins; members read and write threads, sorted by upvotes; admins remove threads and members, and a
-- removed member cannot rejoin; sub-groups need the group first; counts stay right.
begin;
create extension if not exists pgtap with schema extensions;
select plan(25);

insert into auth.users (id, phone, aud, role)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, '9100000000' || n, 'authenticated', 'authenticated'
  from generate_series(1, 4) n;
insert into public.profiles (id, full_name, city, confirmed_adult)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, 'Person ' || n, 'jaipur', true
  from generate_series(1, 4) n;

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
create temporary table grp on commit drop as select public.create_community_group('Jaipur brokers', 'Deals and doubts') as id;
grant select on grp to authenticated;
select results_eq($$select city, member_count from public.community_groups$$, $$values ('jaipur', 1)$$,
  'a new group is in its creator''s city, with them as its first member');
select is(private.community_role((select id from grp)), 'admin', 'the creator is admin');
select throws_ok($$insert into public.community_groups (name, city) values ('Direct', 'jaipur')$$, '42501', null,
  'groups are created only through create_community_group');

insert into public.group_threads (group_id, title) select id, 'Best area for plots under 30 lakh?' from grp;

-- Person 2 joins and reads; person 3 has not joined.
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select is((select count(*) from public.group_threads), 0::bigint, 'people outside a group cannot read its threads');
select throws_ok($$insert into public.group_threads (group_id, title) select id, 'Hi' from grp$$, '42501', null,
  '... or start one');
select public.join_community_group((select id from grp));
select is((select count(*) from public.group_threads), 1::bigint, 'after joining, they read the threads');
insert into public.group_threads (group_id, title) select id, 'Is Jagatpura good for rentals?' from grp;
insert into public.group_thread_replies (thread_id, body) select id, 'Yes, near the college' from public.group_threads where title like 'Is Jagatpura%';
select is((select reply_count from public.group_threads where title like 'Is Jagatpura%'), 1, 'replies are counted by the server');

-- Upvotes: person 1 and 2 upvote the Jagatpura thread, so it tops the list.
insert into public.group_thread_upvotes (thread_id) select id from public.group_threads where title like 'Is Jagatpura%';
select throws_ok($$insert into public.group_thread_upvotes (thread_id) select id from public.group_threads where title like 'Is Jagatpura%'$$,
  '23505', null, 'one upvote per person');
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
insert into public.group_thread_upvotes (thread_id) select id from public.group_threads where title like 'Is Jagatpura%';
select results_eq(
  $$select title, upvote_count from public.group_threads where group_id = (select id from grp) order by upvote_count desc, id desc$$,
  $$values ('Is Jagatpura good for rentals?', 2), ('Best area for plots under 30 lakh?', 0)$$,
  'threads sort by upvotes'
);
delete from public.group_thread_upvotes;
select is((select upvote_count from public.group_threads where title like 'Is Jagatpura%'), 1, 'taking an upvote back counts too');

-- Sub-groups
select lives_ok($$select public.create_community_group('Rentals', null, (select id from grp))$$, 'a member makes a sub-group');
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000003", "role": "authenticated"}';
select throws_ok($$select public.join_community_group((select id from public.community_groups where name = 'Rentals'))$$,
  'P0001', 'not_a_member', 'joining a sub-group needs its group first');

-- Person 2 joins the Rentals sub-group; being removed from the main group must end that too (checked below).
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select public.join_community_group((select id from public.community_groups where name = 'Rentals'));
insert into public.group_threads (group_id, title) select id, 'Rent in Mansarovar?' from public.community_groups where name = 'Rentals';
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select throws_ok($$select public.create_community_group('Third level', null, (select id from public.community_groups where name = 'Rentals'))$$,
  'P0001', 'sub_group_of_sub_group', 'sub-groups go one level deep only');

-- Admin removes a thread and a member.
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select throws_ok($$select public.remove_group_thread((select id from public.group_threads limit 1))$$, 'P0001', 'not_admin',
  'members cannot remove threads');
select throws_ok($$select public.remove_community_member((select id from grp), 'a0000000-0000-0000-0000-000000000001')$$,
  'P0001', 'not_admin', '... or members');
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select lives_ok($$select public.remove_group_thread((select id from public.group_threads where title like 'Is Jagatpura%'))$$,
  'an admin removes a thread');
select is((select count(*) from public.group_threads where group_id = (select id from grp)), 1::bigint, 'a removed thread disappears');
select public.remove_community_member((select id from grp), 'a0000000-0000-0000-0000-000000000002');
select is((select member_count from public.community_groups where id = (select id from grp)), 1, 'a removed member no longer counts');
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select is((select count(*) from public.group_threads), 0::bigint, 'a removed member cannot read the group');
select throws_ok($$select public.join_community_group((select id from grp))$$, 'P0001', 'removed_from_group',
  '... or join again');
select is((select count(*) from public.group_threads where group_id = (select id from public.community_groups where name = 'Rentals')),
  0::bigint, '... or read the sub-groups they had joined');
select throws_ok(
  $$insert into public.group_threads (group_id, title) select id, 'Still here' from public.community_groups where name = 'Rentals'$$,
  '42501', null, '... or post in them');
select is(private.community_role((select id from public.community_groups where name = 'Rentals')), 'removed',
  'removal from a group counts as removal from its sub-groups');

-- The admin leaves: someone else becomes admin.
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000004", "role": "authenticated"}';
select public.join_community_group((select id from grp));
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select public.leave_community_group((select id from grp));
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000004", "role": "authenticated"}';
select is(private.community_role((select id from grp)), 'admin', 'when the last admin leaves, a member becomes admin');

set local role anon;
select is((select count(*) from public.community_groups), 0::bigint, 'people who are not signed in see no groups');

select * from finish();
rollback;
