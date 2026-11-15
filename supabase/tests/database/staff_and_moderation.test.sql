-- Admin panel rules: only staff (by role) see queues and act; every action is audited; three reports hold an item;
-- remove hides it everywhere; three strikes suspend; RERA approval shows the tick, rejection gives a reason.
begin;
create extension if not exists pgtap with schema extensions;
select plan(24);

insert into auth.users (id, phone, aud, role)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, '9100000000' || n, 'authenticated', 'authenticated'
  from generate_series(1, 6) n;
insert into public.profiles (id, full_name, city, confirmed_adult)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, 'Person ' || n, 'jaipur', true
  from generate_series(1, 6) n;
-- Person 1 is admin, 2 moderator, 3 verifier; 4 posts spam; 5 and 6 are members.
insert into public.staff_members (user_id, role) values
  ('a0000000-0000-0000-0000-000000000001', 'admin'),
  ('a0000000-0000-0000-0000-000000000002', 'moderator'),
  ('a0000000-0000-0000-0000-000000000003', 'verifier');
insert into public.posts (id, author_id, body) values
  ('10000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000004', 'Buy followers cheap'),
  ('10000000-0000-0000-0000-000000000002', 'a0000000-0000-0000-0000-000000000004', 'Spam two'),
  ('10000000-0000-0000-0000-000000000003', 'a0000000-0000-0000-0000-000000000004', 'Spam three');

set local role authenticated;
-- Members 5 and 6 and the verifier report the first post: three reports hold it.
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000005", "role": "authenticated"}';
insert into public.reports (subject_type, subject_id, reason) values ('post', '10000000-0000-0000-0000-000000000001', 'spam');
select throws_ok($$select * from public.moderation_queue()$$, '42501', 'not_staff', 'members cannot open the moderation queue');
select is(public.my_staff_role(), null, 'members have no staff role');
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000006", "role": "authenticated"}';
insert into public.reports (subject_type, subject_id, reason) values ('post', '10000000-0000-0000-0000-000000000001', 'scam');
select is((select count(*) from public.posts where id = '10000000-0000-0000-0000-000000000001'), 1::bigint, 'two reports do not hide a post');
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000003", "role": "authenticated"}';
insert into public.reports (subject_type, subject_id, reason) values ('post', '10000000-0000-0000-0000-000000000001', 'spam');
select throws_ok($$select * from public.moderation_queue()$$, '42501', 'not_staff', 'a verifier cannot moderate');
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000005", "role": "authenticated"}';
select is((select count(*) from public.posts where id = '10000000-0000-0000-0000-000000000001'), 0::bigint,
  'a post reported by three people is held (hidden) until a moderator decides');

-- The moderator sees the item with its content and decides.
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select results_eq(
  $$select subject_type, report_count, content, author_name, held from public.moderation_queue()$$,
  $$values ('post', 3::bigint, 'Buy followers cheap', 'Person 4', true)$$,
  'the moderator sees what was reported, by whom it was written, how often, and that it is held'
);
select lives_ok($$select public.resolve_reports('post', '10000000-0000-0000-0000-000000000001', 'remove')$$, 'the moderator removes it');
select is((select count(*) from public.moderation_queue()), 0::bigint, 'it leaves the queue');
reset role;
select is((select hidden_reason from public.posts where id = '10000000-0000-0000-0000-000000000001'), 'removed', 'it stays hidden, as removed');
select is((select count(*) from public.account_strikes where user_id = 'a0000000-0000-0000-0000-000000000004'), 1::bigint, 'the author gets a strike');
select is((select count(*) from public.notifications where user_id = 'a0000000-0000-0000-0000-000000000004' and kind = 'content_removed'), 1::bigint,
  'and is told');
select is((select count(*) from public.audit_log where action = 'report.removed' and actor_id = 'a0000000-0000-0000-0000-000000000002'), 1::bigint,
  'the action is in the audit log with who did it');
set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
-- Two moderators, or a double click, deciding the same item must not count it twice.
select throws_ok($$select public.resolve_reports('post', '10000000-0000-0000-0000-000000000001', 'remove')$$, 'P0001',
  'nothing_to_resolve', 'an item already decided cannot be decided again (no second strike)');
reset role;

-- Dismiss releases a hold; it is not a strike.
set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000005", "role": "authenticated"}';
insert into public.reports (subject_type, subject_id, reason) values ('post', '10000000-0000-0000-0000-000000000002', 'other');
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select public.resolve_reports('post', '10000000-0000-0000-0000-000000000002', 'dismiss');
reset role;
select is((select count(*) from public.account_strikes where user_id = 'a0000000-0000-0000-0000-000000000004'), 1::bigint, 'dismissing is not a strike');

-- Two more confirmed violations: suspended.
set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000005", "role": "authenticated"}';
insert into public.reports (subject_type, subject_id, reason) values ('post', '10000000-0000-0000-0000-000000000003', 'spam');
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000006", "role": "authenticated"}';
insert into public.reports (subject_type, subject_id, reason) values ('post', '10000000-0000-0000-0000-000000000002', 'spam');
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select public.resolve_reports('post', '10000000-0000-0000-0000-000000000003', 'warn');
select public.resolve_reports('post', '10000000-0000-0000-0000-000000000002', 'remove');
select is((select count(*) from public.profiles where id = 'a0000000-0000-0000-0000-000000000004'), 0::bigint,
  'a third strike suspends the account: it disappears everywhere');
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000004", "role": "authenticated"}';
select isnt(public.my_account_suspended_at(), null, 'the suspended person can be told why they cannot get in');
reset role;
select is((select banned_until from auth.users where id = 'a0000000-0000-0000-0000-000000000004'), 'infinity'::timestamptz,
  '... and sign-in refuses them for good');
set local role authenticated;

-- RERA review.
reset role;
insert into public.verification_requests (id, user_id, rera_number, certificate_path) overriding system value values
  (900, 'a0000000-0000-0000-0000-000000000005', 'RAJ/A/2024/1234', 'a0000000-0000-0000-0000-000000000005/rera.jpg'),
  (901, 'a0000000-0000-0000-0000-000000000006', 'RAJ/A/2024/5678', 'a0000000-0000-0000-0000-000000000006/rera.jpg');
insert into storage.objects (bucket_id, name) values ('rera-certificates', 'a0000000-0000-0000-0000-000000000005/rera.jpg');
set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select throws_ok($$select * from public.verification_queue()$$, '42501', 'not_staff', 'a moderator cannot review verifications');
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000003", "role": "authenticated"}';
select is((select count(*) from public.verification_queue()), 2::bigint, 'the verifier sees pending requests');
select is((select count(*) from storage.objects where bucket_id = 'rera-certificates' and name = 'a0000000-0000-0000-0000-000000000005/rera.jpg'), 1::bigint, '... and can open the certificates');
select public.review_verification(900, true);
select throws_ok($$select public.review_verification(901, false)$$, 'P0001', 'reason_needed', 'a rejection needs a reason');
select public.review_verification(901, false, 'The certificate photo is blurred');
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000006", "role": "authenticated"}';
select results_eq($$select full_name, verified from public.profiles where id in
    ('a0000000-0000-0000-0000-000000000005', 'a0000000-0000-0000-0000-000000000006') order by full_name$$,
  $$values ('Person 5', true), ('Person 6', false)$$,
  'approval shows the tick to everyone');
select is((select rejection_reason from public.verification_requests where id = 901), 'The certificate photo is blurred',
  'the person sees why, to fix it and send again');

-- Staff management is admin only.
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select throws_ok($$select public.set_staff_role('a0000000-0000-0000-0000-000000000005', 'admin')$$, '42501', 'not_staff',
  'only admins add staff');

select * from finish();
rollback;
