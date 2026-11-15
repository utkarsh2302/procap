-- Orphan files: post photos and chat files a day old that no post or message points to are queued for removal;
-- files in use, and fresh uploads still being saved, are left alone.
begin;
create extension if not exists pgtap with schema extensions;
select plan(2);
-- The queue is shared with local app and web test runs; this test looks only at what it queues itself.
delete from public.storage_cleanup_queue;

insert into auth.users (id, phone, aud, role) values
  ('a0000000-0000-0000-0000-000000000001', '910000000001', 'authenticated', 'authenticated');
insert into public.profiles (id, full_name, city, confirmed_adult) values ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur', true);
insert into public.posts (author_id, photos) values
  ('a0000000-0000-0000-0000-000000000001', '[{"id": "0123456789abcdef0123456789abcdef", "width": 10, "height": 10}]');
insert into storage.objects (bucket_id, name, created_at) values
  ('post-photos', 'a0000000-0000-0000-0000-000000000001/0123456789abcdef0123456789abcdef', now() - interval '2 days'),
  ('post-photos', 'a0000000-0000-0000-0000-000000000001/0123456789abcdef0123456789abcdef-preview', now() - interval '2 days'),
  ('post-photos', 'a0000000-0000-0000-0000-000000000001/ffffffffffffffffffffffffffffffff', now() - interval '2 days'),
  ('post-photos', 'a0000000-0000-0000-0000-000000000001/eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee', now()),
  ('chat-media', '10000000-0000-0000-0000-000000000001/20000000-0000-0000-0000-000000000001.jpg', now() - interval '2 days');

select is(private.queue_orphan_files(), 2, 'two orphans found');
select results_eq(
  $$select bucket_id, object_name from public.storage_cleanup_queue order by bucket_id$$,
  $$values ('chat-media', '10000000-0000-0000-0000-000000000001/20000000-0000-0000-0000-000000000001.jpg'),
           ('post-photos', 'a0000000-0000-0000-0000-000000000001/ffffffffffffffffffffffffffffffff')$$,
  'only day-old files nothing points to are queued (not a post''s photo or preview, not a fresh upload)'
);

select * from finish();
rollback;
