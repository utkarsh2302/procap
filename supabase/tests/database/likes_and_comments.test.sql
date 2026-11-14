-- Likes and comments: people like and comment only as themselves, counts are kept right by the server,
-- and replies hang off a top-level comment of the same post.
begin;
create extension if not exists pgtap with schema extensions;
select plan(22);

insert into auth.users (id, phone, aud, role) values
  ('a0000000-0000-0000-0000-000000000001', '910000000001', 'authenticated', 'authenticated'),
  ('b0000000-0000-0000-0000-000000000002', '910000000002', 'authenticated', 'authenticated'),
  ('c0000000-0000-0000-0000-000000000003', '910000000003', 'authenticated', 'authenticated');
insert into public.profiles (id, full_name, city, confirmed_adult) values
  ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur', true),
  ('b0000000-0000-0000-0000-000000000002', 'Ravi', 'jaipur', true),
  ('c0000000-0000-0000-0000-000000000003', 'Neha', 'jaipur', true);
insert into public.posts (id, author_id, body) values
  ('10000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', 'Asha''s post'),
  ('10000000-0000-0000-0000-000000000002', 'a0000000-0000-0000-0000-000000000001', 'Another post');

select has_index('public', 'post_comments', 'post_comments_thread_idx', 'top-level comments are read in order through an index');
select has_index('public', 'post_comments', 'post_comments_replies_idx', 'replies are read in order through an index');

set local role authenticated;

-- Likes
set local request.jwt.claims = '{"sub": "b0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select lives_ok($$insert into public.post_likes (post_id) values ('10000000-0000-0000-0000-000000000001')$$, 'a person likes a post');
select throws_ok(
  $$insert into public.post_likes (post_id) values ('10000000-0000-0000-0000-000000000001')$$,
  '23505', null,
  'a person likes a post only once'
);
select throws_ok(
  $$insert into public.post_likes (post_id, user_id) values ('10000000-0000-0000-0000-000000000002', 'c0000000-0000-0000-0000-000000000003')$$,
  '42501', null,
  'a person cannot like on someone else''s behalf'
);
set local request.jwt.claims = '{"sub": "c0000000-0000-0000-0000-000000000003", "role": "authenticated"}';
select lives_ok($$insert into public.post_likes (post_id) values ('10000000-0000-0000-0000-000000000001')$$, 'a second person likes the post');
select is((select like_count from public.posts where id = '10000000-0000-0000-0000-000000000001'), 2, 'the post counts both likes');
select is((select count(*) from public.post_likes), 1::bigint, 'a person sees only their own likes');
select throws_ok(
  $$update public.posts set like_count = 1000 where id = '10000000-0000-0000-0000-000000000001'$$,
  '42501', null,
  'nobody can set a count by hand'
);
select lives_ok($$delete from public.post_likes where post_id = '10000000-0000-0000-0000-000000000001'$$, 'a person takes back their like');
select is((select like_count from public.posts where id = '10000000-0000-0000-0000-000000000001'), 1, 'the count goes down again');
set local request.jwt.claims = '{"sub": "b0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select is((select count(*) from public.post_likes), 1::bigint, 'taking back a like does not touch other people''s likes');

-- Comments and replies
select lives_ok(
  $$insert into public.post_comments (post_id, body) values ('10000000-0000-0000-0000-000000000001', 'Which sector?')$$,
  'a person comments on a post'
);
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select lives_ok(
  $$insert into public.post_comments (post_id, parent_id, body)
    values ('10000000-0000-0000-0000-000000000001', (select id from public.post_comments where body = 'Which sector?'), 'Sector 26')$$,
  'a person replies to a comment'
);
select results_eq(
  $$select comment_count from public.posts where id = '10000000-0000-0000-0000-000000000001'$$,
  $$values (2)$$,
  'the post counts comments and replies'
);
select results_eq(
  $$select reply_count from public.post_comments where body = 'Which sector?'$$,
  $$values (1)$$,
  'the comment counts its replies'
);
select throws_ok(
  $$insert into public.post_comments (post_id, parent_id, body)
    values ('10000000-0000-0000-0000-000000000001', (select id from public.post_comments where body = 'Sector 26'), 'Reply to a reply')$$,
  '42501', null,
  'replies are one level deep, like Facebook: a reply answers a top-level comment'
);
select throws_ok(
  $$insert into public.post_comments (post_id, parent_id, body)
    values ('10000000-0000-0000-0000-000000000002', (select id from public.post_comments where body = 'Which sector?'), 'Wrong post')$$,
  '42501', null,
  'a reply belongs to the same post as its comment'
);
select throws_ok(
  $$insert into public.post_comments (post_id, author_id, body)
    values ('10000000-0000-0000-0000-000000000001', 'b0000000-0000-0000-0000-000000000002', 'Pretending to be Ravi')$$,
  '42501', null,
  'a person cannot comment as someone else'
);
select throws_ok(
  $$insert into public.post_comments (post_id, body) values ('10000000-0000-0000-0000-000000000001', '  ')$$,
  '23514', null,
  'a comment cannot be empty'
);

set local role anon;
select is((select count(*) from public.post_comments), 0::bigint, 'people who are not signed in see no comments');

reset role;
update public.profiles set deleted_at = now() where id = 'b0000000-0000-0000-0000-000000000002';
set local role authenticated;
set local request.jwt.claims = '{"sub": "c0000000-0000-0000-0000-000000000003", "role": "authenticated"}';
select results_eq(
  $$select body from public.post_comments$$,
  $$values ('Sector 26')$$,
  'comments of a deleted account disappear at once'
);

select * from finish();
rollback;
