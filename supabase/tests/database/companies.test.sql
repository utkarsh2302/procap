-- Company accounts: only ProCap admins create a company; its owners manage its staff; owners and editors edit the
-- page and projects; every signed-in person sees company pages and follows them; the follower count follows along.
begin;
create extension if not exists pgtap with schema extensions;
select plan(18);

insert into auth.users (id, phone, aud, role)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, '9100000000' || n, 'authenticated', 'authenticated'
  from generate_series(1, 5) n;
insert into public.profiles (id, full_name, city, confirmed_adult)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, 'Person ' || n, 'jaipur', true
  from generate_series(1, 5) n;
-- Person 1 is a ProCap admin, 2 will own the company, 3 will edit it, 4 and 5 are associates.
insert into public.staff_members (user_id, role) values ('a0000000-0000-0000-0000-000000000001', 'admin');

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select throws_ok($$select public.create_company('Shree Homes', 'jaipur', 'a0000000-0000-0000-0000-000000000002')$$,
  '42501', 'not_staff', 'people cannot create companies themselves');
select throws_ok($$insert into public.companies (name, city) values ('Fake Homes', 'jaipur')$$, '42501', null,
  '... not even directly');

set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
create temporary table shree on commit drop as
  select public.create_company('Shree Homes', 'jaipur', 'a0000000-0000-0000-0000-000000000002') as id;
grant select on shree to authenticated;

set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select results_eq($$select role from public.company_members where user_id = (select auth.uid())$$, $$values ('owner')$$,
  'the first owner is in place');
select lives_ok($$select public.add_company_member((select id from shree), 'a0000000-0000-0000-0000-000000000003', 'editor')$$,
  'the owner adds an editor');
select lives_ok($$update public.companies set about = 'Plots and villas in Jaipur since 2001' where id = (select id from shree)$$,
  'the owner edits the page');
select throws_ok($$update public.companies set name = 'Renamed' where id = (select id from shree)$$, '42501', null,
  'the name is changed only by ProCap admins');
select throws_ok($$select public.remove_company_member((select id from shree), 'a0000000-0000-0000-0000-000000000002')$$,
  'P0001', 'last_owner', 'the last owner cannot leave the company without an owner');

set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000003", "role": "authenticated"}';
select lives_ok($$insert into public.company_projects (company_id, name, locality) values ((select id from shree), 'Shree Enclave', 'Ajmer Road')$$,
  'an editor adds a project');
select throws_ok($$select public.add_company_member((select id from shree), 'a0000000-0000-0000-0000-000000000004', 'owner')$$,
  '42501', 'not_company_owner', 'an editor cannot add staff');

set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000004", "role": "authenticated"}';
select results_eq($$select name, about from public.companies$$, $$values ('Shree Homes', 'Plots and villas in Jaipur since 2001')$$,
  'every signed-in person sees the company page');
select results_eq($$select name, locality from public.company_projects$$, $$values ('Shree Enclave', 'Ajmer Road')$$,
  '... and its projects');
select is((select count(*) from public.company_members), 0::bigint, 'but not who runs it');
update public.companies set about = 'Hacked' where id = (select id from shree);
select is((select about from public.companies), 'Plots and villas in Jaipur since 2001', 'associates cannot edit a company');
insert into public.company_follows (company_id) values ((select id from shree));
select is(jsonb_array_length(public.export_my_data() -> 'company_follows'), 1, 'a person''s data export lists the companies they follow');
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000005", "role": "authenticated"}';
insert into public.company_follows (company_id) values ((select id from shree));
select is((select follower_count from public.companies), 2, 'two people follow it; the count is kept for the page');
delete from public.company_follows;
select is((select follower_count from public.companies), 1, 'unfollowing lowers it');
select is((select count(*) from public.company_follows), 0::bigint, 'people see only their own follows');

reset role;
select is((select count(*) from public.audit_log where action = 'company.create' and target_id = (select id::text from shree)), 1::bigint,
  'an admin created it, audited');

select * from finish();
rollback;
