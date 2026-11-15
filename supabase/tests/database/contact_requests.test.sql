-- Contact requests: company staff send a findable associate a request with an offer; it is private to them; accepting
-- opens a chat that starts with the offer; a decline still looks unanswered to the company; 30 a month per company.
begin;
create extension if not exists pgtap with schema extensions;
select plan(12);

insert into auth.users (id, phone, aud, role)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, '9100000000' || n, 'authenticated', 'authenticated'
  from generate_series(1, 5) n;
insert into public.profiles (id, full_name, city, confirmed_adult)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, 'Person ' || n, 'jaipur', true
  from generate_series(1, 5) n;
-- Person 1 recruits for Shree Homes; 2 and 3 let companies find them; 4 does not; 5 is an outsider.
insert into public.consents (user_id, kind, granted, notice_version) values
  ('a0000000-0000-0000-0000-000000000002', 'recruiter_visibility', true, '2026-11-13'),
  ('a0000000-0000-0000-0000-000000000003', 'recruiter_visibility', true, '2026-11-13');
insert into public.companies (id, name, city) values ('c0000000-0000-0000-0000-000000000001', 'Shree Homes', 'jaipur');
insert into public.company_members (company_id, user_id, role) values ('c0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', 'editor');

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
create temporary table sent on commit drop as
  select public.send_contact_request('c0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000002',
    'Join our sales team: 2% on every plot') as to_2,
  public.send_contact_request('c0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000003',
    'Weekend site visits, paid') as to_3;
grant select on sent to authenticated;
select throws_ok($$select public.send_contact_request('c0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000004', 'Hi')$$,
  'P0001', 'person_not_found', 'people who did not let companies find them cannot be contacted');
select throws_ok($$select public.send_contact_request('c0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000002', 'Again')$$,
  'P0001', 'request_open', 'one open request per person');

set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000005", "role": "authenticated"}';
select throws_ok($$select public.send_contact_request('c0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000003', 'Hi')$$,
  '42501', 'not_company_staff', 'only the company''s staff send requests');
select is((select count(*) from public.contact_requests), 0::bigint, 'nobody else sees the requests');

-- Person 2 accepts: a chat with the recruiter opens, starting with the offer.
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select results_eq($$select message, company_name from public.my_contact_requests()$$,
  $$values ('Join our sales team: 2% on every plot', 'Shree Homes')$$, 'the associate sees the request and who sent it');
create temporary table chat on commit drop as select public.accept_contact_request((select to_2 from sent)) as id;
grant select on chat to authenticated;
select results_eq($$select body from public.messages where conversation_id = (select id from chat)$$,
  $$values ('Join our sales team: 2% on every plot')$$, 'accepting opens a chat that starts with the offer');
select is((select count(*) from public.my_contact_requests()), 0::bigint, 'an answered request leaves the list');

-- Person 3 declines; the company cannot tell.
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000003", "role": "authenticated"}';
select lives_ok($$select public.decline_contact_request((select to_3 from sent))$$, 'the associate declines');
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select results_eq($$select person_name, answer from public.company_contact_requests('c0000000-0000-0000-0000-000000000001') order by person_name$$,
  $$values ('Person 2', 'accepted'), ('Person 3', 'waiting')$$,
  'the company sees acceptances; a decline still looks unanswered');
select throws_ok($$select status from public.contact_requests$$, '42501', null, 'the company cannot read the status column');

-- The monthly cap: 30 requests per company per calendar month.
reset role;
-- 28 more sent this month, already answered (answered requests still count toward the 30).
insert into public.contact_requests (company_id, person_id, sent_by, message, status)
  select 'c0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000004', 'a0000000-0000-0000-0000-000000000001', 'Filler', 'accepted'
  from generate_series(1, 28);
set local role authenticated;
select throws_ok($$select public.send_contact_request('c0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000003', 'One more')$$,
  'P0001', 'monthly_limit', 'a company sends at most 30 requests a month');
select is((select used from public.company_contact_quota('c0000000-0000-0000-0000-000000000001')), 30, 'the company sees how many it used');

select * from finish();
rollback;
