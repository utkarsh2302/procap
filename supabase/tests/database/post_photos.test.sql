-- Photo posts: up to 10 photos with their sizes, photos only in the author's own folder, and no empty posts.
begin;
create extension if not exists pgtap with schema extensions;
select plan(14);

insert into auth.users (id, phone, aud, role) values
  ('a0000000-0000-0000-0000-000000000001', '910000000001', 'authenticated', 'authenticated'),
  ('b0000000-0000-0000-0000-000000000002', '910000000002', 'authenticated', 'authenticated');
insert into public.profiles (id, full_name, city, confirmed_adult) values
  ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur', true);

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';

select lives_ok(
  $$insert into storage.objects (bucket_id, name)
    values ('post-photos', 'a0000000-0000-0000-0000-000000000001/0123456789abcdef0123456789abcdef')$$,
  'a person uploads a post photo into their own folder'
);
select throws_ok(
  $$insert into storage.objects (bucket_id, name)
    values ('post-photos', 'b0000000-0000-0000-0000-000000000002/0123456789abcdef0123456789abcdef')$$,
  '42501', null,
  'a person cannot upload into someone else''s folder'
);
select lives_ok(
  $$insert into public.posts (photos) values ('[{"id": "0123456789abcdef0123456789abcdef", "width": 540, "height": 720}]')$$,
  'a post can be photos with no text'
);
select lives_ok(
  $$insert into public.posts (body, photos) values ('Site visit photos',
    (select jsonb_agg(jsonb_build_object('id', md5(n::text), 'width', 720, 'height', 540)) from generate_series(1, 10) n))$$,
  'a post can have text and up to 10 photos'
);
select is(
  (select photos from public.posts where body is null),
  '[{"id": "0123456789abcdef0123456789abcdef", "width": 540, "height": 720}]'::jsonb,
  'the photo list is stored as sent'
);
select is(
  (select photos from public.posts where body = 'Site visit photos') -> 0 -> 'width',
  '720'::jsonb,
  'each photo keeps its size, so the feed can make room for it before it loads'
);
select throws_ok(
  $$insert into public.posts (body, photos) values ('Too many',
    (select jsonb_agg(jsonb_build_object('id', md5(n::text), 'width', 720, 'height', 540)) from generate_series(1, 11) n))$$,
  '23514', null,
  'at most 10 photos'
);
select throws_ok(
  $$insert into public.posts (photos) values ('[]')$$,
  '23514', null,
  'a post needs text or at least one photo'
);
select throws_ok(
  $$insert into public.posts (photos) values ('[{"id": "../../b0000000/secret", "width": 540, "height": 720}]')$$,
  '23514', null,
  'a photo id is 32 hex characters, so it cannot point outside the author''s folder'
);
select throws_ok(
  $$insert into public.posts (photos) values ('[{"id": "0123456789abcdef0123456789abcdef", "width": 0, "height": 720}]')$$,
  '23514', null,
  'a photo size must be a positive whole number'
);
select throws_ok(
  $$insert into public.posts (photos) values ('[{"id": "0123456789abcdef0123456789abcdef", "width": 540, "height": 720, "extra": 1}]')$$,
  '23514', null,
  'a photo holds only its id and size'
);
select throws_ok(
  $$insert into public.posts (photos) values ('[{}]')$$,
  '23514', null,
  'an empty photo entry is refused (it would break every feed that shows it)'
);
select throws_ok(
  $$insert into public.posts (photos) values ('[{"id": "0123456789abcdef0123456789abcdef", "width": 540, "height": null}]')$$,
  '23514', null,
  'a photo size cannot be missing'
);
select throws_ok(
  $$insert into public.posts (photos) values ('{"id": "0123456789abcdef0123456789abcdef"}')$$,
  '23514', null,
  'photos must be a list'
);

select * from finish();
rollback;
