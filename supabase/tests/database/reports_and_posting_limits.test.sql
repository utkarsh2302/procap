-- Reports: saved with their reason, once per person per item, only for things the reporter can see, and never
-- readable by people. Posting limits block spam.
begin;
create extension if not exists pgtap with schema extensions;
select plan(15);

insert into auth.users (id, phone, aud, role) values
  ('a0000000-0000-0000-0000-000000000001', '910000000001', 'authenticated', 'authenticated'),
  ('b0000000-0000-0000-0000-000000000002', '910000000002', 'authenticated', 'authenticated');
insert into public.profiles (id, full_name, city, confirmed_adult) values
  ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur', true),
  ('b0000000-0000-0000-0000-000000000002', 'Ravi', 'jaipur', true);
insert into public.posts (id, author_id, body) values
  ('10000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', 'Cheap plots, pay cash now');
insert into public.post_comments (id, post_id, author_id, body) values
  ('20000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', 'DM me');

set local role authenticated;
set local request.jwt.claims = '{"sub": "b0000000-0000-0000-0000-000000000002", "role": "authenticated"}';

select lives_ok(
  $$insert into public.reports (subject_type, subject_id, reason) values ('post', '10000000-0000-0000-0000-000000000001', 'scam')$$,
  'a person reports a post'
);
select lives_ok(
  $$insert into public.reports (subject_type, subject_id, reason) values ('comment', '20000000-0000-0000-0000-000000000001', 'spam')$$,
  'a person reports a comment'
);
select throws_ok(
  $$insert into public.reports (subject_type, subject_id, reason) values ('post', '10000000-0000-0000-0000-000000000001', 'spam')$$,
  '23505', null,
  'the same person reports the same post only once'
);
select throws_ok(
  $$insert into public.reports (subject_type, subject_id, reason) values ('post', '10000000-0000-0000-0000-000000000001', 'boring')$$,
  '23514', null,
  'a report has one of the listed reasons'
);
select throws_ok(
  $$insert into public.reports (subject_type, subject_id, reason) values ('post', '10000000-0000-0000-0000-000000000099', 'spam')$$,
  '42501', null,
  'a post that does not exist (or cannot be seen) cannot be reported'
);
select throws_ok(
  $$insert into public.reports (reporter_id, subject_type, subject_id, reason)
    values ('a0000000-0000-0000-0000-000000000001', 'comment', '20000000-0000-0000-0000-000000000001', 'spam')$$,
  '42501', null,
  'a person cannot report in someone else''s name'
);
select throws_ok($$select * from public.reports$$, '42501', null, 'people cannot read reports, not even their own');

reset role;
select results_eq(
  $$select reporter_id::text, subject_type, reason from public.reports order by subject_type$$,
  $$values ('b0000000-0000-0000-0000-000000000002', 'comment', 'spam'), ('b0000000-0000-0000-0000-000000000002', 'post', 'scam')$$,
  'reports are saved with who reported, what and why'
);

-- A deleted account's comments are hidden, so they cannot be reported (row-level security is checked before the
-- one-report-per-item rule, so this is refused even though Ravi reported the comment already).
update public.profiles set deleted_at = now() where id = 'a0000000-0000-0000-0000-000000000001';
set local role authenticated;
set local request.jwt.claims = '{"sub": "b0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select throws_ok(
  $$insert into public.reports (subject_type, subject_id, reason) values ('comment', '20000000-0000-0000-0000-000000000001', 'abuse')$$,
  '42501', null,
  'a deleted account''s comment cannot be reported'
);

-- Posting limits: 10 posts an hour.
select lives_ok(
  $$insert into public.posts (body) select 'Listing ' || n from generate_series(1, 10) n$$,
  'ten posts in an hour are fine'
);
select throws_ok($$insert into public.posts (body) values ('Listing 11')$$, 'P0001', 'rate_limited', 'the eleventh post in an hour is blocked');
reset role;
update public.posts set created_at = now() - interval '61 minutes' where author_id = 'b0000000-0000-0000-0000-000000000002';
set local role authenticated;
select lives_ok($$insert into public.posts (body) values ('Next hour')$$, 'posting works again an hour later');

-- 60 comments an hour.
reset role;
update public.profiles set deleted_at = null where id = 'a0000000-0000-0000-0000-000000000001';
set local role authenticated;
select lives_ok(
  $$insert into public.post_comments (post_id, body) select '10000000-0000-0000-0000-000000000001', 'Call ' || n from generate_series(1, 60) n$$,
  'sixty comments in an hour are fine'
);
select throws_ok(
  $$insert into public.post_comments (post_id, body) values ('10000000-0000-0000-0000-000000000001', 'Call 61')$$,
  'P0001', 'rate_limited',
  'the sixty-first comment in an hour is blocked'
);
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select lives_ok(
  $$insert into public.post_comments (post_id, body) values ('10000000-0000-0000-0000-000000000001', 'Asha replies')$$,
  'one person''s limit does not block anyone else'
);

select * from finish();
rollback;
