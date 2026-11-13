-- RERA verification requests: people submit only their own, see only their own, and cannot approve themselves.
begin;
create extension if not exists pgtap with schema extensions;
select plan(13);

insert into auth.users (id, phone, aud, role) values
  ('a0000000-0000-0000-0000-000000000001', '910000000001', 'authenticated', 'authenticated'),
  ('b0000000-0000-0000-0000-000000000002', '910000000002', 'authenticated', 'authenticated');

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';

select lives_ok(
  $$insert into storage.objects (bucket_id, name) values ('rera-certificates', 'a0000000-0000-0000-0000-000000000001/certificate-1.jpg')$$,
  'a person uploads their certificate into their own folder'
);
select lives_ok(
  $$insert into public.verification_requests (rera_number, certificate_path)
    values ('RAJ/A/2019/1234', 'a0000000-0000-0000-0000-000000000001/certificate-1.jpg')$$,
  'a person asks for verification with their RERA number and certificate'
);
select is(
  (select status from public.verification_requests where user_id = 'a0000000-0000-0000-0000-000000000001'),
  'pending',
  'a new request waits for review'
);
select throws_ok(
  $$insert into public.verification_requests (rera_number, certificate_path)
    values ('RAJ/A/2019/1234', 'a0000000-0000-0000-0000-000000000001/certificate-2.jpg')$$,
  '23505', null,
  'only one request can wait for review at a time'
);
select throws_ok(
  $$insert into public.verification_requests (rera_number, certificate_path, status)
    values ('RAJ/A/2019/1234', 'a0000000-0000-0000-0000-000000000001/certificate-3.jpg', 'approved')$$,
  '42501', null,
  'a person cannot approve their own request'
);
select throws_ok(
  $$update public.verification_requests set status = 'approved'$$,
  '42501', null,
  'a person cannot change a request after sending it'
);
select throws_ok(
  $$insert into public.verification_requests (rera_number, certificate_path) values ('raj a 1', 'a0000000-0000-0000-0000-000000000001/x.jpg')$$,
  '23514', null,
  'the RERA number must be capital letters, digits, slashes, spaces or dashes'
);
select throws_ok(
  $$insert into storage.objects (bucket_id, name) values ('rera-certificates', 'a0000000-0000-0000-0000-000000000001/extra.jpg')$$,
  '42501', null,
  'no more certificate uploads while a request waits for review'
);

set local request.jwt.claims = '{"sub": "b0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select is((select count(*) from public.verification_requests), 0::bigint, 'a person cannot see someone else''s requests');
select is(
  (select count(*) from storage.objects where bucket_id = 'rera-certificates' and name like 'a0000000-0000-0000-0000-000000000001/%'),
  0::bigint,
  'a person cannot see someone else''s certificate'
);
select throws_ok(
  $$insert into public.verification_requests (rera_number, certificate_path)
    values ('RAJ/A/2019/9999', 'a0000000-0000-0000-0000-000000000001/certificate-1.jpg')$$,
  '42501', null,
  'a person cannot submit someone else''s certificate as their own'
);

reset role;
update public.verification_requests set status = 'rejected', rejection_reason = 'Certificate photo is blurred', reviewed_at = now()
  where user_id = 'a0000000-0000-0000-0000-000000000001';
set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select lives_ok(
  $$insert into public.verification_requests (rera_number, certificate_path)
    values ('RAJ/A/2019/1234', 'a0000000-0000-0000-0000-000000000001/certificate-2.jpg')$$,
  'after a rejection the person can ask again'
);

reset role;
insert into storage.objects (bucket_id, name)
  select 'rera-certificates', 'b0000000-0000-0000-0000-000000000002/old-' || n from generate_series(1, 10) as n;
set local role authenticated;
set local request.jwt.claims = '{"sub": "b0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select throws_ok(
  $$insert into storage.objects (bucket_id, name) values ('rera-certificates', 'b0000000-0000-0000-0000-000000000002/eleventh.jpg')$$,
  '42501', null,
  'at most 10 certificate files per person'
);

select * from finish();
rollback;
