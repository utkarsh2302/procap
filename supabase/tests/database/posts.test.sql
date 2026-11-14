-- Posts: people post only as themselves, every signed-in person reads the feed, and posts of deleted accounts disappear.
begin;
create extension if not exists pgtap with schema extensions;
select plan(12);

insert into auth.users (id, phone, aud, role) values
  ('a0000000-0000-0000-0000-000000000001', '910000000001', 'authenticated', 'authenticated'),
  ('b0000000-0000-0000-0000-000000000002', '910000000002', 'authenticated', 'authenticated'),
  ('c0000000-0000-0000-0000-000000000003', '910000000003', 'authenticated', 'authenticated');

-- Profiles are created directly here; the onboarding rules for creating them have their own tests.
-- C has signed in but not finished setup, so has no profile.
insert into public.profiles (id, full_name, city, confirmed_adult) values
  ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur', true),
  ('b0000000-0000-0000-0000-000000000002', 'Ravi', 'jaipur', true);

select has_index('public', 'posts', 'posts_feed_idx', 'the feed reads posts newest first through an index');

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';

select lives_ok(
  $$insert into public.posts (body) values ('New 2 BHK project launched near Vaishali Nagar')$$,
  'a person writes a text post'
);
select results_eq(
  $$select author_id::text, kind from public.posts$$,
  $$values ('a0000000-0000-0000-0000-000000000001', 'post')$$,
  'the post is theirs and is a normal post unless they choose a short update'
);
select throws_ok(
  $$insert into public.posts (author_id, body) values ('b0000000-0000-0000-0000-000000000002', 'Pretending to be Ravi')$$,
  '42501', null,
  'a person cannot post as someone else'
);
select throws_ok($$insert into public.posts (body) values ('   ')$$, '23514', null, 'a post cannot be empty');
select throws_ok($$insert into public.posts (body) values (repeat('a', 2001))$$, '23514', null, 'a post is at most 2000 characters');
select throws_ok(
  $$insert into public.posts (kind, body) values ('advert', 'Buy now')$$,
  '23514', null,
  'a post is either a normal post or a short update'
);

set local request.jwt.claims = '{"sub": "b0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select is((select count(*) from public.posts), 1::bigint, 'other signed-in people see the post');
select throws_ok(
  $$delete from public.posts$$,
  '42501', null,
  'a person cannot delete someone else''s post'
);

set local request.jwt.claims = '{"sub": "c0000000-0000-0000-0000-000000000003", "role": "authenticated"}';
select throws_ok(
  $$insert into public.posts (body) values ('Hello')$$,
  '23503', null,
  'a person must finish their profile before posting'
);

set local role anon;
select is((select count(*) from public.posts), 0::bigint, 'people who are not signed in see no posts');

reset role;
update public.profiles set deleted_at = now() where id = 'a0000000-0000-0000-0000-000000000001';
set local role authenticated;
set local request.jwt.claims = '{"sub": "b0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select is((select count(*) from public.posts), 0::bigint, 'posts of a deleted account disappear at once');

select * from finish();
rollback;
