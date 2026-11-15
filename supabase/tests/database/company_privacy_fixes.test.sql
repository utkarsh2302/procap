-- Fixes from the security review of offers and contact requests: asking again after a decline looks like an open
-- request (so a decline stays private and nobody is asked twice); only the company's staff read an offer's counts;
-- accepting a request from someone who has left the company opens no chat.
begin;
create extension if not exists pgtap with schema extensions;
select plan(7);

insert into auth.users (id, phone, aud, role)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, '9100000000' || n, 'authenticated', 'authenticated'
  from generate_series(1, 4) n;
insert into public.profiles (id, full_name, city, confirmed_adult)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, 'Person ' || n, 'jaipur', true
  from generate_series(1, 4) n;
-- Persons 1 and 4 recruit for Shree Homes; 2 and 3 let companies find them.
insert into public.consents (user_id, kind, granted, notice_version) values
  ('a0000000-0000-0000-0000-000000000002', 'recruiter_visibility', true, '2026-11-13'),
  ('a0000000-0000-0000-0000-000000000003', 'recruiter_visibility', true, '2026-11-13');
insert into public.companies (id, name, city) values ('c0000000-0000-0000-0000-000000000001', 'Shree Homes', 'jaipur');
insert into public.company_members (company_id, user_id, role) values
  ('c0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', 'owner'),
  ('c0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000004', 'editor');
insert into public.company_offers (id, company_id, kind, title, starts_on, ends_on, view_count, opt_in_count) values
  ('f0000000-0000-0000-0000-000000000001', 'c0000000-0000-0000-0000-000000000001', 'incentive', 'Diwali bonus',
   current_date - 1, current_date + 10, 7, 3);

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
create temporary table sent on commit drop as
  select public.send_contact_request('c0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000002', 'Offer') as to_2;
grant select on sent to authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000004", "role": "authenticated"}';
create temporary table sent_by_4 on commit drop as
  select public.send_contact_request('c0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000003', 'Offer') as to_3;
grant select on sent_by_4 to authenticated;

set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select public.decline_contact_request((select to_2 from sent));
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select throws_ok($$select public.send_contact_request('c0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000002', 'Again')$$,
  'P0001', 'request_open', 'asking again after a decline looks the same as a request still waiting');
reset role;
select is((select count(*) from public.notifications where user_id = 'a0000000-0000-0000-0000-000000000002'), 1::bigint,
  'and the person who said no is not asked again');

-- Counts are for the company only.
set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select results_eq($$select title from public.company_offers$$, $$values ('Diwali bonus')$$, 'associates see the offer');
select throws_ok($$select view_count from public.company_offers$$, '42501', null, '... but not its counts');
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select results_eq($$select view_count, opt_in_count from public.company_offer_counts('c0000000-0000-0000-0000-000000000001')$$,
  $$values (7, 3)$$, 'the company''s staff read them');

-- Person 4 leaves the company; their request can no longer open a chat with them.
reset role;
delete from public.company_members where user_id = 'a0000000-0000-0000-0000-000000000004';
set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000003", "role": "authenticated"}';
select throws_ok($$select public.accept_contact_request((select to_3 from sent_by_4))$$, 'P0001', 'person_not_found',
  'a request from someone who left the company opens no chat');
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select throws_ok($$select * from public.company_offer_counts('c0000000-0000-0000-0000-000000000001')$$, '42501', 'not_company_staff',
  'nobody else reads the counts');

select * from finish();
rollback;
