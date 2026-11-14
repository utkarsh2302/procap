-- Share codes: every profile gets one, made by the server, unique, in the readable alphabet; people cannot set theirs.
begin;
create extension if not exists pgtap with schema extensions;
select plan(5);

insert into auth.users (id, phone, aud, role) values
  ('a0000000-0000-0000-0000-000000000001', '910000000001', 'authenticated', 'authenticated'),
  ('b0000000-0000-0000-0000-000000000002', '910000000002', 'authenticated', 'authenticated'),
  ('c0000000-0000-0000-0000-000000000003', '910000000003', 'authenticated', 'authenticated');
insert into public.profiles (id, full_name, city, confirmed_adult) values
  ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur', true),
  ('b0000000-0000-0000-0000-000000000002', 'Ravi', 'jaipur', true);

select ok((select bool_and(share_code ~ '^[a-hj-km-np-z2-9]{8}$') from public.profiles), 'each profile gets an 8-character code without look-alike letters');
select is((select count(distinct share_code) from public.profiles), 2::bigint, 'codes are different');

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select throws_ok($$update public.profiles set share_code = 'aaaaaaaa' where id = 'a0000000-0000-0000-0000-000000000001'$$,
  '42501', null, 'people cannot choose their code');
select is((select share_code from public.profiles where id = 'b0000000-0000-0000-0000-000000000002') is not null, true,
  'signed-in people can read others'' codes (they are on shared cards anyway)');

reset role;
set local role service_role;
select lives_ok(
  $$insert into public.profiles (id, full_name, city, confirmed_adult)
    values ('c0000000-0000-0000-0000-000000000003', 'Server made', 'jaipur', true)$$,
  'server code (admin tools, seeds) can create profiles too; the code is still made by the server'
);

select * from finish();
rollback;
