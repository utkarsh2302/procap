-- Company hardening (security review of company accounts): a company always keeps a live owner, a ProCap admin can
-- give a stuck company an owner, a logo must be the company's own file, and company staff can find their logo files
-- (so replacing a logo deletes the old one).
begin;
create extension if not exists pgtap with schema extensions;
select plan(7);
-- The queue is shared with local app and web test runs; this test looks only at what it queues itself.
delete from public.storage_cleanup_queue;

insert into auth.users (id, phone, aud, role)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, '9100000000' || n, 'authenticated', 'authenticated'
  from generate_series(1, 4) n;
insert into public.profiles (id, full_name, city, confirmed_adult)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, 'Person ' || n, 'jaipur', true
  from generate_series(1, 4) n;
-- Persons 1 and 2 own the company; 2 is then suspended. Person 3 is a ProCap admin; 4 an associate.
insert into public.staff_members (user_id, role) values ('a0000000-0000-0000-0000-000000000003', 'admin');
insert into public.companies (id, name, city) values ('c0000000-0000-0000-0000-000000000001', 'Shree Homes', 'jaipur');
insert into public.company_members (company_id, user_id, role) values
  ('c0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', 'owner'),
  ('c0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000002', 'owner');
update public.profiles set suspended_at = now() where id = 'a0000000-0000-0000-0000-000000000002';
insert into storage.objects (bucket_id, name, created_at) values
  ('company-logos', 'c0000000-0000-0000-0000-000000000001/0b5e8a1c-6d6f-4b8e-9a51-1f2d3c4b5a69.png', now() - interval '90 days'),
  ('company-logos', 'c0000000-0000-0000-0000-000000000001/7c1d2e3f-4a5b-4c6d-8e7f-90a1b2c3d4e5.png', now() - interval '90 days');

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select throws_ok($$select public.add_company_member('c0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', 'editor')$$,
  'P0001', 'last_owner', 'the only live owner cannot step down while the other owner is suspended');
select throws_ok($$update public.companies set logo_path = 'c0000000-0000-0000-0000-000000000002/other.png'$$, '23514', null,
  'a logo must be a file in the company''s own folder');
select lives_ok($$update public.companies set logo_path = 'c0000000-0000-0000-0000-000000000001/0b5e8a1c-6d6f-4b8e-9a51-1f2d3c4b5a69.png'$$,
  '... like the one the dashboard uploads');
select is((select count(*) from storage.objects where bucket_id = 'company-logos'), 2::bigint,
  'company staff find their logo files, so the old one can be deleted');

set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000004", "role": "authenticated"}';
select is((select count(*) from storage.objects where bucket_id = 'company-logos'), 0::bigint, '... nobody else lists them');

-- A company whose owners are all gone can be given one by a ProCap admin.
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000003", "role": "authenticated"}';
select lives_ok($$select public.add_company_member('c0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000004', 'owner')$$,
  'a ProCap admin can add an owner');

-- A replaced logo the dashboard could not delete is removed by the nightly job, however old it is.
reset role;
select private.queue_orphan_files();
select results_eq($$select object_name from public.storage_cleanup_queue where bucket_id = 'company-logos'$$,
  $$values ('c0000000-0000-0000-0000-000000000001/7c1d2e3f-4a5b-4c6d-8e7f-90a1b2c3d4e5.png')$$,
  'a logo no company shows is queued for removal; the one in use is not');

select * from finish();
rollback;
