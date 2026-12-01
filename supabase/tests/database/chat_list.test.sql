-- The chat list shows only the person's own chats with messages, newest first, with the other person's name.
begin;
create extension if not exists pgtap with schema extensions;
select plan(9);

insert into auth.users (id, phone, aud, role) values
  ('a0000000-0000-0000-0000-000000000001', '910000000001', 'authenticated', 'authenticated'),
  ('b0000000-0000-0000-0000-000000000002', '910000000002', 'authenticated', 'authenticated'),
  ('c0000000-0000-0000-0000-000000000003', '910000000003', 'authenticated', 'authenticated');
insert into public.profiles (id, full_name, city, confirmed_adult) values
  ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur', true),
  ('b0000000-0000-0000-0000-000000000002', 'Ravi', 'jaipur', true),
  ('c0000000-0000-0000-0000-000000000003', 'Neha', 'kota', true);

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
create temporary table chats on commit drop as select
  public.start_direct_conversation('b0000000-0000-0000-0000-000000000002') as with_ravi,
  public.start_direct_conversation('c0000000-0000-0000-0000-000000000003') as with_neha;
grant select on chats to authenticated;

select is((select count(*) from public.my_chats()), 0::bigint, 'chats without messages are not listed');

insert into public.messages (conversation_id, body) select with_ravi, 'Hi Ravi' from chats;
reset role;
update public.conversations set last_message_at = now() - interval '1 hour';
set local role authenticated;
insert into public.messages (conversation_id, body) select with_neha, 'Hi Neha' from chats;

select results_eq(
  $$select other_name, last_message_preview from public.my_chats()$$,
  $$values ('Neha', 'Hi Neha'), ('Ravi', 'Hi Ravi')$$,
  'chats are listed newest first, with the other person and the last message'
);
select results_eq(
  $$select other_name from public.my_chats(
      (select last_message_at from public.my_chats() limit 1), (select conversation_id from public.my_chats() limit 1))$$,
  $$values ('Ravi')$$,
  'the next page continues after the cursor'
);

set local request.jwt.claims = '{"sub": "b0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select results_eq($$select other_name from public.my_chats()$$, $$values ('Asha')$$, 'each person sees only their own chats');

-- Unread counts, like WhatsApp's green bubble: the other person's messages since the reader last saw the chat.
select is((select unread_count from public.my_chats()), 1, 'a message from the other person is unread');
insert into public.messages (conversation_id, body) select with_ravi, 'Hi Asha' from chats;
select is((select unread_count from public.my_chats()), 1, 'the reader''s own messages are never unread');
select public.mark_chat_seen((select with_ravi from chats), now(), true);
select is((select unread_count from public.my_chats()), 0, 'seeing the chat clears its unread count');

set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select set_eq(
  $$select other_name, unread_count from public.my_chats()$$,
  $$values ('Neha', 0), ('Ravi', 1)$$,
  'each person has their own unread counts'
);

set local role anon;
select throws_ok($$select * from public.my_chats()$$, '42501', null, 'people who are not signed in have no chat list');

select * from finish();
rollback;
