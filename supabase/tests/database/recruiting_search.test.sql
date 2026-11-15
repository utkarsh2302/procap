-- Recruiting search: a company's staff find associates by city and experience, a page at a time; anyone who has not
-- turned on "Let companies find me" never appears, nor do suspended or deleted accounts; only company staff search.
begin;
create extension if not exists pgtap with schema extensions;
select plan(6);

insert into auth.users (id, phone, aud, role)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, '9100000000' || n, 'authenticated', 'authenticated'
  from generate_series(1, 7) n;
-- Person 1 recruits for Shree Homes. In Jaipur: Asha (6 years), Bina (2 years), Chetan (8 years, did not agree),
-- Dev (10 years, suspended), Esha (4 years, agreed then turned it off). In Kota: Farid (9 years).
insert into public.profiles (id, full_name, city, confirmed_adult, experience_years) values
  ('a0000000-0000-0000-0000-000000000001', 'Recruiter', 'jaipur', true, null),
  ('a0000000-0000-0000-0000-000000000002', 'Asha', 'jaipur', true, 6),
  ('a0000000-0000-0000-0000-000000000003', 'Bina', 'jaipur', true, 2),
  ('a0000000-0000-0000-0000-000000000004', 'Chetan', 'jaipur', true, 8),
  ('a0000000-0000-0000-0000-000000000005', 'Dev', 'jaipur', true, 10),
  ('a0000000-0000-0000-0000-000000000006', 'Esha', 'jaipur', true, 4),
  ('a0000000-0000-0000-0000-000000000007', 'Farid', 'kota', true, 9);
insert into public.consents (user_id, kind, granted, notice_version, created_at) values
  ('a0000000-0000-0000-0000-000000000002', 'recruiter_visibility', true, '2026-11-13', now()),
  ('a0000000-0000-0000-0000-000000000003', 'recruiter_visibility', true, '2026-11-13', now()),
  ('a0000000-0000-0000-0000-000000000005', 'recruiter_visibility', true, '2026-11-13', now()),
  ('a0000000-0000-0000-0000-000000000006', 'recruiter_visibility', true, '2026-11-13', now() - interval '1 day'),
  ('a0000000-0000-0000-0000-000000000006', 'recruiter_visibility', false, '2026-11-13', now()),
  ('a0000000-0000-0000-0000-000000000007', 'recruiter_visibility', true, '2026-11-13', now());
update public.profiles set suspended_at = now() where id = 'a0000000-0000-0000-0000-000000000005';
insert into public.companies (id, name, city) values ('c0000000-0000-0000-0000-000000000001', 'Shree Homes', 'jaipur');
insert into public.company_members (company_id, user_id, role) values ('c0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', 'editor');

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select results_eq(
  $$select full_name from public.search_associates('c0000000-0000-0000-0000-000000000001', 'jaipur')$$,
  $$values ('Asha'), ('Bina')$$,
  'only people who let companies find them, live, in the city, by name'
);
select results_eq(
  $$select full_name from public.search_associates('c0000000-0000-0000-0000-000000000001', 'jaipur', 5)$$,
  $$values ('Asha')$$,
  'with at least 5 years of experience'
);
select results_eq(
  $$select full_name from public.search_associates('c0000000-0000-0000-0000-000000000001', 'jaipur', null, 'Asha',
      'a0000000-0000-0000-0000-000000000002')$$,
  $$values ('Bina')$$,
  'the next page continues after the last person shown'
);
select results_eq(
  $$select full_name from public.search_associates('c0000000-0000-0000-0000-000000000001', 'kota')$$,
  $$values ('Farid')$$,
  'any city can be searched'
);

set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select throws_ok($$select * from public.search_associates('c0000000-0000-0000-0000-000000000001', 'jaipur')$$,
  '42501', 'not_company_staff', 'only the company''s staff search');
set local role anon;
select throws_ok($$select * from public.search_associates('c0000000-0000-0000-0000-000000000001', 'jaipur')$$,
  '42501', null, 'nobody signed out searches');

select * from finish();
rollback;
