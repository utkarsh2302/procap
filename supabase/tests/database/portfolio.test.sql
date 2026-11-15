-- Portfolio: people add projects they worked on and achievements to their profile; signed-in people see them as they
-- see the profile (not a deleted or suspended person's); only the owner changes them.
begin;
create extension if not exists pgtap with schema extensions;
select plan(7);

insert into auth.users (id, phone, aud, role)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, '9100000000' || n, 'authenticated', 'authenticated'
  from generate_series(1, 2) n;
insert into public.profiles (id, full_name, city, confirmed_adult)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, 'Person ' || n, 'jaipur', true
  from generate_series(1, 2) n;

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select lives_ok($$insert into public.portfolio_items (kind, title, detail, year) values
    ('project', 'Shree Enclave', 'Sold 40 plots', 2025), ('achievement', 'Top seller, Jaipur', null, 2026)$$,
  'a person adds a project and an achievement');
select throws_ok($$insert into public.portfolio_items (user_id, kind, title) values ('a0000000-0000-0000-0000-000000000002', 'project', 'Fake')$$,
  '42501', null, 'only to their own portfolio');
select throws_ok($$insert into public.portfolio_items (kind, title, year) values ('project', 'Time travel', 1800)$$,
  '23514', null, 'the year must be real');

set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select results_eq($$select title from public.portfolio_items order by year$$, $$values ('Shree Enclave'), ('Top seller, Jaipur')$$,
  'other signed-in people see it');
delete from public.portfolio_items;
select is((select count(*) from public.portfolio_items), 2::bigint, 'nobody else removes it');

reset role;
update public.profiles set suspended_at = now() where id = 'a0000000-0000-0000-0000-000000000001';
set local role authenticated;
select is((select count(*) from public.portfolio_items), 0::bigint, 'a suspended person''s portfolio disappears with them');
select is(jsonb_array_length((select public.export_my_data() -> 'portfolio')), 0, 'the export lists the person''s own portfolio');

select * from finish();
rollback;
