-- Events and consents are rate limited like every other table people insert into directly.
begin;
create extension if not exists pgtap with schema extensions;
select plan(4);

insert into auth.users (id, phone, aud, role) values
  ('a0000000-0000-0000-0000-000000000001', '910000000001', 'authenticated', 'authenticated');
insert into public.consents (user_id, kind, granted, notice_version, created_at) values
  ('a0000000-0000-0000-0000-000000000001', 'personalised_feed', true, '2026-11-14', now() - interval '2 hours');

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';

select lives_ok(
  $$insert into public.events (name) select 'view' from generate_series(1, 1000)$$,
  'a busy person logs 1000 events in ten minutes'
);
select throws_ok($$insert into public.events (name) values ('view')$$, 'P0001', 'rate_limited',
  'the 1001st event in ten minutes is refused');

select lives_ok(
  $$insert into public.consents (kind, granted, notice_version)
    select 'location', n % 2 = 0, '2026-11-14' from generate_series(1, 100) n$$,
  'a person changes their switches many times in an hour'
);
select throws_ok($$insert into public.consents (kind, granted, notice_version) values ('location', true, '2026-11-14')$$,
  'P0001', 'rate_limited', 'past 100 changes an hour, consents are refused');

select * from finish();
rollback;
