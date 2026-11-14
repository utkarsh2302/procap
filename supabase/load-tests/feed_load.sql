-- Feed load test (plan Checkpoint 2): 10 lakh posts, read as a signed-in person through row-level security.
-- Run against the LOCAL database only; everything is rolled back:
--   psql postgresql://postgres:postgres@127.0.0.1:57322/postgres -f supabase/load-tests/feed_load.sql
-- Kept outside supabase/tests so `supabase test db` does not run it (it takes about a minute).
--
-- Results on 14 Nov 2026 (MacBook, local Supabase), budget 300 ms:
--   first page 6.6 ms; a page 5 lakh posts deep 4.3 ms; a tag page that deep 4 ms.
--   With 3 lakh profiles: first page 3.3 ms, deep page 0.5 ms (profile checks become per-row index lookups).
--   Ranked Home feed (Task 3.4), person with 500 connections and 100 follows: first call 150-190 ms (plans the
--   function), then 13-22 ms; next page 7 ms.
\timing on
begin;
-- Seeding skips triggers (posting limits, hashtags, counts): this measures reading, not writing.
set local session_replication_role = replica;
insert into auth.users (id, phone, aud, role)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, '91' || (8000000000 + n), 'authenticated', 'authenticated'
  from generate_series(1, 10000) n;
insert into public.profiles (id, full_name, city, confirmed_adult)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, 'Person ' || n, 'jaipur', true
  from generate_series(1, 10000) n;
insert into public.posts (author_id, body, created_at, city)
  select ('a0000000-0000-0000-0000-' || lpad((1 + n % 10000)::text, 12, '0'))::uuid, 'Post ' || n || ' #plots',
         now() - make_interval(secs => n * 3), 'jaipur'
  from generate_series(1, 1000000) n;
insert into public.post_hashtags (post_id, tag, post_created_at)
  select id, 'plots', created_at from public.posts;
-- Person 1 has 500 connections, follows 100 people and allows a personalised feed (for the ranked feed below).
insert into public.connections (requester_id, addressee_id, status, connected_at)
  select 'a0000000-0000-0000-0000-000000000001', ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, 'accepted', now()
  from generate_series(2, 501) n;
insert into public.follows (follower_id, followee_id)
  select 'a0000000-0000-0000-0000-000000000001', ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid
  from generate_series(600, 699) n;
insert into public.consents (user_id, kind, granted, notice_version)
  values ('a0000000-0000-0000-0000-000000000001', 'personalised_feed', true, '2026-11-14');
set local session_replication_role = origin;
analyze public.posts; analyze public.profiles; analyze public.post_hashtags; analyze public.connections; analyze public.follows;

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';

-- First page, the shape PostgREST runs for Post.columns (profile embed inner, own like, tags).
explain (analyze, buffers, costs off)
select p.id, p.body, p.created_at, a.full_name, (select count(*) from public.post_likes l where l.post_id = p.id) as my_like,
  (select array_agg(h.tag) from public.post_hashtags h where h.post_id = p.id) as tags
from public.posts p join public.profiles a on a.id = p.author_id
order by p.created_at desc, p.id desc limit 10;

-- A page deep in the feed (after 5 lakh posts), with the bounded cursor.
select created_at as cur_t, id as cur_id from public.posts order by created_at desc, id desc offset 500000 limit 1 \gset
explain (analyze, buffers, costs off)
select p.id, p.body, p.created_at, a.full_name
from public.posts p join public.profiles a on a.id = p.author_id
where p.created_at <= :'cur_t' and (p.created_at < :'cur_t' or (p.created_at = :'cur_t' and p.id < :'cur_id'))
order by p.created_at desc, p.id desc limit 10;

-- Tag page deep down.
explain (analyze, buffers, costs off)
select h.post_id from public.post_hashtags h join public.posts p on p.id = h.post_id
where h.tag = 'plots' and h.post_created_at <= :'cur_t'
  and (h.post_created_at < :'cur_t' or (h.post_created_at = :'cur_t' and h.post_id < :'cur_id'))
order by h.post_created_at desc, h.post_id desc limit 10;
-- The ranked Home feed (Task 3.4): first page, and a later page by its cursor.
explain (analyze, costs off) select * from public.ranked_feed(now());
select score as rank_score, post_id as rank_id, scored_as_of as rank_as_of from public.ranked_feed() offset 9 limit 1 \gset
explain (analyze, costs off) select * from public.ranked_feed(:'rank_as_of', :rank_score, :'rank_id');
rollback;
