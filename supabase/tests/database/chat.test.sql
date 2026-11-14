-- Chat: one conversation per pair, only members read or send, a retried send is saved once, and only members can
-- join the chat's Realtime channel, where nobody can broadcast directly.
begin;
create extension if not exists pgtap with schema extensions;
select plan(20);

insert into auth.users (id, phone, aud, role) values
  ('a0000000-0000-0000-0000-000000000001', '910000000001', 'authenticated', 'authenticated'),
  ('b0000000-0000-0000-0000-000000000002', '910000000002', 'authenticated', 'authenticated'),
  ('c0000000-0000-0000-0000-000000000003', '910000000003', 'authenticated', 'authenticated');
insert into public.profiles (id, full_name, city, confirmed_adult) values
  ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur', true),
  ('b0000000-0000-0000-0000-000000000002', 'Ravi', 'jaipur', true),
  ('c0000000-0000-0000-0000-000000000003', 'Neha', 'kota', true);

select ok(
  exists (select 1 from pg_inherits where inhparent = 'public.messages'::regclass
          and inhrelid::regclass::text = 'private.messages_' || to_char(now() at time zone 'UTC', 'YYYY_MM')),
  'messages are split by month, with this month''s partition ready'
);

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
create temporary table chat on commit drop as
  select public.start_direct_conversation('b0000000-0000-0000-0000-000000000002') as id;
grant select on chat to authenticated;

select is(
  public.start_direct_conversation('b0000000-0000-0000-0000-000000000002'), (select id from chat),
  'opening the chat again gives the same conversation'
);
select throws_ok(
  $$select public.start_direct_conversation('a0000000-0000-0000-0000-000000000001')$$,
  'P0001', 'invalid_person', 'nobody chats with themselves'
);
select throws_ok(
  $$select public.start_direct_conversation('d0000000-0000-0000-0000-000000000004')$$,
  'P0001', 'person_not_found', 'a person who does not exist cannot be messaged'
);
select throws_ok(
  $$insert into public.conversations (created_by) values ('a0000000-0000-0000-0000-000000000001')$$,
  '42501', null, 'conversations are only created through start_direct_conversation'
);

select lives_ok(
  $$insert into public.messages (id, conversation_id, body)
    values ('30000000-0000-0000-0000-000000000001', (select id from chat), 'Hi Ravi, is the plot still available?')$$,
  'a member sends a message'
);
select lives_ok(
  $$insert into public.messages (id, conversation_id, body)
    values ('30000000-0000-0000-0000-000000000001', (select id from chat), 'Hi Ravi, is the plot still available?')$$,
  'sending the same message again (a retry) succeeds'
);
select is((select count(*) from public.messages), 1::bigint, '... and the retry is saved only once');
select results_eq(
  $$select last_message_preview, last_sender_id::text from public.conversations$$,
  $$values ('Hi Ravi, is the plot still available?', 'a0000000-0000-0000-0000-000000000001')$$,
  'the chat list shows the last message'
);
select throws_ok(
  $$insert into public.messages (conversation_id, body) values ((select id from chat), e'\n ')$$,
  '23514', null, 'an empty message is refused'
);

set local request.jwt.claims = '{"sub": "b0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select is(public.start_direct_conversation('a0000000-0000-0000-0000-000000000001'), (select id from chat),
  'the other person opening the chat gets the same conversation');
select is((select body from public.messages), 'Hi Ravi, is the plot still available?', 'the other member reads the message');
select is((select count(*) from public.conversation_members), 2::bigint, 'members see who is in the chat');

set local request.jwt.claims = '{"sub": "c0000000-0000-0000-0000-000000000003", "role": "authenticated"}';
select is((select count(*) from public.messages), 0::bigint, 'someone outside the chat cannot read its messages');
select is((select count(*) from public.conversations), 0::bigint, '... or see the conversation');
select throws_ok(
  $$insert into public.messages (conversation_id, body) values ((select id from chat), 'Let me in')$$,
  '42501', null, '... or send into it'
);

-- Realtime: joining a private channel reads realtime.messages with realtime.topic set to the channel name.
select set_config('realtime.topic', 'conversation:' || (select id from chat), true);
reset role;
insert into realtime.messages (topic, extension, event, payload, private)
  values ('conversation:' || (select id from chat), 'broadcast', 'message', '{}', true);
set local role authenticated;
select is((select count(*) from realtime.messages), 0::bigint, 'someone outside the chat cannot join its channel');
set local request.jwt.claims = '{"sub": "b0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select ok((select count(*) from realtime.messages) > 0, 'a member can join the chat''s channel');
select throws_ok(
  format($$insert into realtime.messages (topic, extension, event, payload, private)
    values (%L, 'broadcast', 'message', '{"body": "fake"}', true)$$, 'conversation:' || (select id from chat)),
  '42501', null, 'nobody broadcasts on the channel directly, so every message is checked and saved first'
);

reset role;
select is(
  (select count(*) from realtime.messages where topic = 'conversation:' || (select id from chat) and event = 'message'
     and payload ->> 'body' = 'Hi Ravi, is the plot still available?'),
  1::bigint,
  'a saved message is pushed to the chat''s channel once'
);

select * from finish();
rollback;
