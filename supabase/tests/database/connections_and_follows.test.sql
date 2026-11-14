-- Connections: request, accept, both see each other; a decline stays hidden from the sender; suggestions leave out
-- anyone already linked. Follows: only as yourself.
begin;
create extension if not exists pgtap with schema extensions;
select plan(29);

insert into auth.users (id, phone, aud, role) values
  ('a0000000-0000-0000-0000-000000000001', '910000000001', 'authenticated', 'authenticated'),
  ('b0000000-0000-0000-0000-000000000002', '910000000002', 'authenticated', 'authenticated'),
  ('c0000000-0000-0000-0000-000000000003', '910000000003', 'authenticated', 'authenticated'),
  ('d0000000-0000-0000-0000-000000000004', '910000000004', 'authenticated', 'authenticated'),
  ('e0000000-0000-0000-0000-000000000005', '910000000005', 'authenticated', 'authenticated');
insert into public.profiles (id, full_name, city, company_name, confirmed_adult) values
  ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur', 'Shree Homes', true),
  ('b0000000-0000-0000-0000-000000000002', 'Ravi', 'jaipur', null, true),
  ('c0000000-0000-0000-0000-000000000003', 'Neha', 'kota', 'shree homes', true),
  ('d0000000-0000-0000-0000-000000000004', 'Vikram', 'jaipur', null, true),
  ('e0000000-0000-0000-0000-000000000005', 'Pooja', 'delhi', null, true);

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';

select results_eq(
  $$select full_name from public.connection_suggestions()$$,
  $$values ('Neha'), ('Vikram'), ('Ravi')$$,
  'suggestions: same company first (any city), then same city, newest first; nobody from elsewhere'
);
select is(public.request_connection('b0000000-0000-0000-0000-000000000002'), 'requested', 'Asha asks Ravi to connect');
select is(public.request_connection('b0000000-0000-0000-0000-000000000002'), 'requested', 'asking again changes nothing');
select throws_ok($$select public.request_connection('a0000000-0000-0000-0000-000000000001')$$, 'P0001', 'invalid_person',
  'nobody connects with themselves');
select throws_ok($$select public.request_connection('f0000000-0000-0000-0000-000000000006')$$, 'P0001', 'person_not_found',
  'a person who does not exist cannot be asked');
select throws_ok(
  $$insert into public.connections (requester_id, addressee_id, status, connected_at)
    values ('a0000000-0000-0000-0000-000000000001', 'd0000000-0000-0000-0000-000000000004', 'accepted', now())$$,
  '42501', null, 'nobody connects themselves to someone directly'
);
select results_eq($$select full_name from public.connection_suggestions()$$, $$values ('Neha'), ('Vikram')$$,
  'suggestions leave out people already asked');

set local request.jwt.claims = '{"sub": "b0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select is(public.connection_status('a0000000-0000-0000-0000-000000000001'), 'request_received', 'Ravi sees Asha''s request');
select results_eq($$select full_name from public.connection_requests()$$, $$values ('Asha')$$, '... in his requests list');
select lives_ok($$select public.accept_connection('a0000000-0000-0000-0000-000000000001')$$, 'Ravi accepts');
select results_eq($$select full_name from public.my_connections()$$, $$values ('Asha')$$, 'Ravi''s connections list has Asha');
select ok(private.are_connected('a0000000-0000-0000-0000-000000000001', 'b0000000-0000-0000-0000-000000000002'),
  'they are connected, whichever way round you ask');

set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select results_eq($$select full_name from public.my_connections()$$, $$values ('Ravi')$$, 'Asha''s list has Ravi');
select is(public.connection_status('b0000000-0000-0000-0000-000000000002'), 'connected', 'Asha sees them connected');

-- Vikram asks Asha; she declines. He still sees "requested" and cannot keep asking.
set local request.jwt.claims = '{"sub": "d0000000-0000-0000-0000-000000000004", "role": "authenticated"}';
select public.request_connection('a0000000-0000-0000-0000-000000000001');
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select public.remove_connection('d0000000-0000-0000-0000-000000000004');
select is(public.connection_status('d0000000-0000-0000-0000-000000000004'), 'none', 'Asha declined Vikram''s request');
select is((select count(*) from public.connection_requests()), 0::bigint, '... so it leaves her requests list');
set local request.jwt.claims = '{"sub": "d0000000-0000-0000-0000-000000000004", "role": "authenticated"}';
select is(public.connection_status('a0000000-0000-0000-0000-000000000001'), 'requested', 'Vikram is not told he was declined');
select throws_ok($$select status from public.connections$$, '42501', null, '... and cannot read the status column to find out');
select is(public.request_connection('a0000000-0000-0000-0000-000000000001'), 'requested', '... and asking again does nothing');
-- Cancelling must look the same whether or not the request was declined, everywhere the sender can look.
select public.remove_connection('a0000000-0000-0000-0000-000000000001');
select is(public.connection_status('a0000000-0000-0000-0000-000000000001'), 'none',
  'after cancelling a declined request, Vikram sees no request, as after cancelling a pending one');
select is((select count(*) from public.connections), 0::bigint, '... and no row');
select ok(exists (select 1 from public.connection_suggestions() where full_name = 'Asha'),
  '... and Asha is back in his suggestions, as after cancelling a pending one');
select is(public.request_connection('a0000000-0000-0000-0000-000000000001'), 'requested', '... nor cancelling and asking again');
select is((select count(*) from public.connections), 1::bigint, 'after asking again he sees one request, as usual');
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select is((select count(*) from public.connection_requests()), 0::bigint, '... so the declined request never comes back');

-- Asha, who declined Vikram, changes her mind and asks him: they connect (he had asked first).
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select is(public.request_connection('d0000000-0000-0000-0000-000000000004'), 'connected',
  'someone who declined a request can still connect later, by asking themselves');

-- Someone outside the pair sees nothing of it.
set local request.jwt.claims = '{"sub": "e0000000-0000-0000-0000-000000000005", "role": "authenticated"}';
select is((select count(*) from public.connections), 0::bigint, 'other people cannot see who is connected');

-- Follows
select lives_ok($$insert into public.follows (followee_id) values ('a0000000-0000-0000-0000-000000000001')$$, 'Pooja follows Asha');
select throws_ok(
  $$insert into public.follows (follower_id, followee_id) values ('b0000000-0000-0000-0000-000000000002', 'a0000000-0000-0000-0000-000000000001')$$,
  '42501', null, 'nobody follows in someone else''s name'
);

select * from finish();
rollback;
