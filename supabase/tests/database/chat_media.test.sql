-- Chat photos and voice notes: a message points only at a file in its own chat's folder named after it; only members
-- upload and open chat files; the chat list knows the last message's kind.
begin;
create extension if not exists pgtap with schema extensions;
select plan(11);

insert into auth.users (id, phone, aud, role) values
  ('a0000000-0000-0000-0000-000000000001', '910000000001', 'authenticated', 'authenticated'),
  ('b0000000-0000-0000-0000-000000000002', '910000000002', 'authenticated', 'authenticated'),
  ('c0000000-0000-0000-0000-000000000003', '910000000003', 'authenticated', 'authenticated');
insert into public.profiles (id, full_name, city, confirmed_adult) values
  ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur', true),
  ('b0000000-0000-0000-0000-000000000002', 'Ravi', 'jaipur', true),
  ('c0000000-0000-0000-0000-000000000003', 'Neha', 'jaipur', true);

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
create temporary table chat on commit drop as
  select public.start_direct_conversation('b0000000-0000-0000-0000-000000000002') as id;
grant select on chat to authenticated;

select lives_ok(
  format($$insert into storage.objects (bucket_id, name) values ('chat-media', %L)$$,
    (select id from chat) || '/30000000-0000-0000-0000-000000000001.jpg'),
  'a member uploads a photo into the chat''s folder'
);
select lives_ok(
  format($$insert into public.messages (id, conversation_id, kind, media_path, media_width, media_height)
    values ('30000000-0000-0000-0000-000000000001', %L, 'photo', %L, 1200, 900)$$,
    (select id from chat), (select id from chat) || '/30000000-0000-0000-0000-000000000001.jpg'),
  'a photo message points at it'
);
select lives_ok(
  format($$insert into public.messages (id, conversation_id, kind, media_path, media_duration_ms)
    values ('30000000-0000-0000-0000-000000000002', %L, 'voice', %L, 4200)$$,
    (select id from chat), (select id from chat) || '/30000000-0000-0000-0000-000000000002.m4a'),
  'a voice note too'
);
select results_eq($$select last_message_kind from public.my_chats()$$, $$values ('voice')$$,
  'the chat list knows the last message was a voice note');
select throws_ok(
  format($$insert into public.messages (id, conversation_id, kind, media_path, media_width, media_height)
    values ('30000000-0000-0000-0000-000000000003', %L, 'photo', 'someone-elses-chat/photo.jpg', 10, 10)$$, (select id from chat)),
  '23514', null, 'a message cannot point at a file outside its own chat''s folder'
);
select throws_ok(
  format($$insert into public.messages (conversation_id, kind) values (%L, 'photo')$$, (select id from chat)),
  '23514', null, 'a photo message needs its file'
);
select throws_ok(
  format($$insert into public.messages (conversation_id, kind, body, media_path) values (%L, 'text', 'Hi', 'x.jpg')$$, (select id from chat)),
  '23514', null, 'a text message carries no file'
);

set local request.jwt.claims = '{"sub": "b0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select is((select count(*) from storage.objects where bucket_id = 'chat-media'), 1::bigint, 'the other member can open the photo');

set local request.jwt.claims = '{"sub": "c0000000-0000-0000-0000-000000000003", "role": "authenticated"}';
select is((select count(*) from storage.objects where bucket_id = 'chat-media'), 0::bigint, 'someone outside the chat cannot');
select throws_ok(
  format($$insert into storage.objects (bucket_id, name) values ('chat-media', %L)$$, (select id from chat) || '/intruder.jpg'),
  '42501', null, '... or upload into it'
);
select throws_ok(
  $$insert into storage.objects (bucket_id, name) values ('chat-media', 'not-a-chat/file.jpg')$$,
  '42501', null, 'a made-up folder is refused'
);

select * from finish();
rollback;
