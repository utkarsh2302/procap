-- Hardening from the security review of the staff and moderation change: a message id cannot be reused to show
-- moderators decoy text; one item gives at most one strike; only admins strike staff; removed and held content is not
-- reachable through photos, chat files or the chat list preview; a reporter's export does not name the moderator.
begin;
create extension if not exists pgtap with schema extensions;
select plan(11);
-- The queue is shared with local app and web test runs; this test looks only at what it queues itself.
delete from public.storage_cleanup_queue;

insert into auth.users (id, phone, aud, role)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, '9100000000' || n, 'authenticated', 'authenticated'
  from generate_series(1, 5) n;
insert into public.profiles (id, full_name, city, confirmed_adult)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, 'Person ' || n, 'jaipur', true
  from generate_series(1, 5) n;
-- Person 1 is admin, 2 moderator; 3 writes; 4 and 5 are members.
insert into public.staff_members (user_id, role) values
  ('a0000000-0000-0000-0000-000000000001', 'admin'),
  ('a0000000-0000-0000-0000-000000000002', 'moderator');

-- Person 3 chats with 4 and with 5.
set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000003", "role": "authenticated"}';
create temporary table chats on commit drop as
  select public.start_direct_conversation('a0000000-0000-0000-0000-000000000004') as with_4,
    public.start_direct_conversation('a0000000-0000-0000-0000-000000000005') as with_5;
grant select on chats to authenticated;
-- A photo message whose file person 4 can open while the message is visible.
insert into storage.objects (bucket_id, name) values ('chat-media', (select with_4 from chats) || '/30000000-0000-0000-0000-000000000002.jpg');
select lives_ok(format($$insert into public.messages (id, conversation_id, kind, media_path, media_width, media_height)
    values ('30000000-0000-0000-0000-000000000002', %L, 'photo', %L, 1200, 900)$$,
    (select with_4 from chats), (select with_4 from chats) || '/30000000-0000-0000-0000-000000000002.jpg'),
  'person 3 sends a photo');
select lives_ok(format($$insert into public.messages (id, conversation_id, body) values
    ('30000000-0000-0000-0000-000000000001', %L, 'Abuse for person 4')$$, (select with_4 from chats)),
  'person 3 sends a message');
select throws_ok(format($$insert into public.messages (id, conversation_id, body) values
    ('30000000-0000-0000-0000-000000000001', %L, 'Hi')$$, (select with_5 from chats)),
  'P0001', 'invalid_message_id', 'the same message id cannot be used in another chat (a decoy for moderators)');

-- Reports: the photo message, a post with photos, and a post by the admin.
reset role;
insert into public.posts (id, author_id, body, photos) values
  ('10000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000003', 'Bad photo',
   '[{"id": "0123456789abcdef0123456789abcdef", "width": 540, "height": 720}]'),
  ('10000000-0000-0000-0000-000000000002', 'a0000000-0000-0000-0000-000000000001', 'Admin post', '[]');
insert into public.reports (reporter_id, subject_type, subject_id, reason) values
  ('a0000000-0000-0000-0000-000000000004', 'message', '30000000-0000-0000-0000-000000000002', 'adult'),
  ('a0000000-0000-0000-0000-000000000004', 'message', '30000000-0000-0000-0000-000000000001', 'abuse'),
  ('a0000000-0000-0000-0000-000000000004', 'post', '10000000-0000-0000-0000-000000000001', 'adult'),
  ('a0000000-0000-0000-0000-000000000004', 'post', '10000000-0000-0000-0000-000000000002', 'spam');

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select throws_ok($$select public.resolve_reports('post', '10000000-0000-0000-0000-000000000002', 'warn')$$,
  'P0001', 'admin_needed', 'a moderator cannot strike a staff member');
select public.resolve_reports('message', '30000000-0000-0000-0000-000000000002', 'remove');
select public.resolve_reports('post', '10000000-0000-0000-0000-000000000001', 'warn');

-- The same post reported again and removed: one violation, one strike; its photos are queued for removal.
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000005", "role": "authenticated"}';
insert into public.reports (subject_type, subject_id, reason) values ('post', '10000000-0000-0000-0000-000000000001', 'other');
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select public.resolve_reports('post', '10000000-0000-0000-0000-000000000001', 'remove');
-- The third strike (person 3 is suspended after this).
select public.resolve_reports('message', '30000000-0000-0000-0000-000000000001', 'remove');

set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000004", "role": "authenticated"}';
select is((select count(*) from storage.objects where bucket_id = 'chat-media'), 0::bigint,
  'a removed message''s photo cannot be opened, even by the person it was sent to');
select is((select last_message_preview from public.conversations where id = (select with_4 from chats)), '',
  'the chat list no longer shows a removed last message');
select is(public.export_my_data() -> 'reports_made' -> 0 -> 'resolved_by', null, 'a reporter''s export does not name the moderator');

reset role;
select is((select count(*) from public.account_strikes where subject_id = '10000000-0000-0000-0000-000000000001'), 1::bigint,
  'one item gives one strike, however often it is decided');
select is((select count(*) from public.account_strikes where user_id = 'a0000000-0000-0000-0000-000000000003'), 3::bigint,
  'two messages and a post are three strikes');
select results_eq(
  $$select bucket_id, object_name from public.storage_cleanup_queue
    where object_name like (select with_4 from chats) || '/%' or object_name like 'a0000000-0000-0000-0000-000000000003/%'
    order by bucket_id, object_name$$,
  $$values ('chat-media', (select with_4 from chats) || '/30000000-0000-0000-0000-000000000002.jpg'),
    ('post-photos', 'a0000000-0000-0000-0000-000000000003/0123456789abcdef0123456789abcdef'),
    ('post-photos', 'a0000000-0000-0000-0000-000000000003/0123456789abcdef0123456789abcdef-preview')$$,
  'removed photos are queued for deletion: post photos are public, so hiding the post is not enough'
);

-- An admin may strike a staff member.
set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select lives_ok($$select public.resolve_reports('post', '10000000-0000-0000-0000-000000000002', 'dismiss')$$,
  'an admin decides reports about staff');

select * from finish();
rollback;
