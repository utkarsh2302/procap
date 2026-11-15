-- Moderators see the photos and voice notes they are asked to judge: the queue names each reported item's files, and
-- a moderator can open a chat file only while its message has open reports (never the rest of the chat).
begin;
create extension if not exists pgtap with schema extensions;
select plan(5);

insert into auth.users (id, phone, aud, role)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, '9100000000' || n, 'authenticated', 'authenticated'
  from generate_series(1, 3) n;
insert into public.profiles (id, full_name, city, confirmed_adult)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, 'Person ' || n, 'jaipur', true
  from generate_series(1, 3) n;
-- Person 1 moderates; 2 sends photos to 3.
insert into public.staff_members (user_id, role) values ('a0000000-0000-0000-0000-000000000001', 'moderator');

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
create temporary table chat on commit drop as
  select public.start_direct_conversation('a0000000-0000-0000-0000-000000000003') as id;
grant select on chat to authenticated;
insert into storage.objects (bucket_id, name) values
  ('chat-media', (select id from chat) || '/30000000-0000-0000-0000-000000000001.jpg'),
  ('chat-media', (select id from chat) || '/30000000-0000-0000-0000-000000000002.jpg');
insert into public.messages (id, conversation_id, kind, media_path, media_width, media_height) values
  ('30000000-0000-0000-0000-000000000001', (select id from chat), 'photo', (select id from chat) || '/30000000-0000-0000-0000-000000000001.jpg', 1200, 900),
  ('30000000-0000-0000-0000-000000000002', (select id from chat), 'photo', (select id from chat) || '/30000000-0000-0000-0000-000000000002.jpg', 1200, 900);
reset role;
insert into public.posts (id, author_id, body, photos) values ('10000000-0000-0000-0000-000000000001',
  'a0000000-0000-0000-0000-000000000002', 'Look', '[{"id": "0123456789abcdef0123456789abcdef", "width": 540, "height": 720}]');
set local role authenticated;

-- Person 3 reports the first photo and the post.
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000003", "role": "authenticated"}';
insert into public.reports (subject_type, subject_id, reason) values
  ('message', '30000000-0000-0000-0000-000000000001', 'adult'),
  ('post', '10000000-0000-0000-0000-000000000001', 'adult');

set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select results_eq(
  $$select subject_type, media from public.moderation_queue() order by subject_type$$,
  $$values ('message', array[(select id from chat) || '/30000000-0000-0000-0000-000000000001.jpg']),
    ('post', array['a0000000-0000-0000-0000-000000000002/0123456789abcdef0123456789abcdef'])$$,
  'the queue names the reported photos'
);
select is((select count(*) from storage.objects where bucket_id = 'chat-media' and name like '%30000000-0000-0000-0000-000000000001.jpg'),
  1::bigint, 'the moderator can open the reported chat photo');
select is((select count(*) from storage.objects where bucket_id = 'chat-media' and name like '%30000000-0000-0000-0000-000000000002.jpg'),
  0::bigint, '... but no other file in that chat');
select public.resolve_reports('message', '30000000-0000-0000-0000-000000000001', 'dismiss');
select is((select count(*) from storage.objects where bucket_id = 'chat-media'), 0::bigint,
  'once decided, the moderator can no longer open it');

set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000003", "role": "authenticated"}';
select is((select count(*) from storage.objects where bucket_id = 'chat-media'), 2::bigint,
  'the people in the chat still open their files');

select * from finish();
rollback;
