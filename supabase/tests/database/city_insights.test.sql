-- City insights for companies: weekly totals of associates per city (all, newly joined, RERA verified) match the
-- profiles; counts under 5 are hidden so no single person can be picked out; only company staff and ProCap admins read
-- them.
begin;
create extension if not exists pgtap with schema extensions;
select plan(6);

insert into auth.users (id, phone, aud, role)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, '9100000000' || n, 'authenticated', 'authenticated'
  from generate_series(1, 12) n;
-- Jaipur: 8 people (6 joined in the week of 2 November 2026, India time; 5 verified). Kota: 3 people. Person 12 is
-- deleted and is not counted.
insert into public.profiles (id, full_name, city, confirmed_adult, created_at, verified)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, 'Person ' || n,
    case when n between 9 and 11 then 'kota' else 'jaipur' end, true,
    case when n <= 6 then '2026-11-03 10:00:00+05:30'::timestamptz else '2026-10-20 10:00:00+05:30'::timestamptz end,
    n <= 5
  from generate_series(1, 12) n;
update public.profiles set deleted_at = now() where id = 'a0000000-0000-0000-0000-000000000012';
-- Person 1 runs a company; person 2 does not.
insert into public.companies (id, name, city) values ('c0000000-0000-0000-0000-000000000001', 'Shree Homes', 'jaipur');
insert into public.company_members (company_id, user_id, role) values ('c0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', 'owner');

select private.refresh_city_insights('2026-11-02');

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select results_eq(
  $$select city, associates, joined, verified from public.city_insights() where week = '2026-11-02' order by city$$,
  $$values ('jaipur', 8, 6, 5), ('kota', null::integer, null::integer, null::integer)$$,
  'company staff see each city''s totals for the week; counts under 5 are hidden'
);
select is((select count(*) from public.city_insights() where week = '2026-11-02'), 2::bigint, 'one row per city');
select lives_ok($$select * from public.city_insights()$$, 'company staff can read them');

set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select throws_ok($$select * from public.city_insights()$$, '42501', 'not_allowed', 'people who run no company cannot');
select throws_ok($$select * from public.city_insights_weekly$$, '42501', null, 'nobody reads the raw numbers directly');

reset role;
insert into public.staff_members (user_id, role) values ('a0000000-0000-0000-0000-000000000002', 'admin');
set local role authenticated;
select is((select count(*) from public.city_insights() where week = '2026-11-02'), 2::bigint, 'ProCap admins can read them');

select * from finish();
rollback;
