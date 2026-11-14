-- Hashtags: taken from post text by the server (Hindi too), read by every signed-in person, and an hourly
-- trending list per city that counts people, not posts.
begin;
create extension if not exists pgtap with schema extensions;
select plan(16);

-- Tags from text
select is(private.extract_hashtags('Plots! #Jaipur #2BHK, #jaipur. #under_score'), array['2bhk', 'jaipur', 'under_score'],
  'tags are taken from the text in lower case, once each, without trailing punctuation');
select is(private.extract_hashtags('नया प्रोजेक्ट #जयपुर #प्लॉट_जयपुर'), array['जयपुर', 'प्लॉट_जयपुर'], 'Hindi tags work');
select is(private.extract_hashtags('No tags here # and #'), '{}'::text[], 'a lone # is not a tag');
select is(private.extract_hashtags(null), '{}'::text[], 'a photo-only post has no tags');
select is(cardinality(private.extract_hashtags((select string_agg('#tag' || n, ' ') from generate_series(1, 12) n))), 10,
  'at most 10 tags per post');
select is(private.extract_hashtags('#' || repeat('a', 51) || ' #ok'), array['ok'], 'tags longer than 50 characters are ignored');

insert into auth.users (id, phone, aud, role) values
  ('a0000000-0000-0000-0000-000000000001', '910000000001', 'authenticated', 'authenticated'),
  ('b0000000-0000-0000-0000-000000000002', '910000000002', 'authenticated', 'authenticated'),
  ('c0000000-0000-0000-0000-000000000003', '910000000003', 'authenticated', 'authenticated');
insert into public.profiles (id, full_name, city, confirmed_adult) values
  ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur', true),
  ('b0000000-0000-0000-0000-000000000002', 'Ravi', 'jaipur', true),
  ('c0000000-0000-0000-0000-000000000003', 'Neha', 'kota', true);

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
insert into public.posts (body) values ('New plots near Ajmer Road #Plots #Jaipur');
select results_eq(
  $$select tag from public.post_hashtags order by tag$$,
  $$values ('jaipur'), ('plots')$$,
  'a new post''s tags are saved by the server'
);
select throws_ok(
  $$insert into public.post_hashtags (post_id, tag, post_created_at) select id, 'fake', now() from public.posts limit 1$$,
  '42501', null,
  'people cannot add tags by hand'
);
set local request.jwt.claims = '{"sub": "b0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select is((select count(*) from public.post_hashtags where tag = 'plots'), 1::bigint, 'other signed-in people see the tags');

-- Trending: Ravi posts #rent three times, Asha and Ravi both use #plots, Neha (Kota) uses #rent once.
insert into public.posts (body) values ('#rent 1BHK'), ('#rent 2BHK'), ('#rent 3BHK'), ('Me too #plots');
set local request.jwt.claims = '{"sub": "c0000000-0000-0000-0000-000000000003", "role": "authenticated"}';
insert into public.posts (body) values ('#rent in Kota');
reset role;
-- An old post does not trend any more.
insert into public.posts (author_id, body, created_at) values ('c0000000-0000-0000-0000-000000000003', '#oldnews', now() - interval '8 days');
select private.refresh_trending_hashtags();
select is((select count(*) from cron.job where jobname = 'refresh-trending-hashtags' and schedule = '0 * * * *'), 1::bigint,
  'the trending list is rebuilt every hour');

set local role authenticated;
select results_eq(
  $$select rank, tag, author_count from public.trending_hashtags where city = 'jaipur' order by rank$$,
  $$values (1::smallint, 'plots', 2), (2::smallint, 'jaipur', 1), (3::smallint, 'rent', 1)$$,
  'Jaipur trends by how many people use a tag, so one person repeating a tag cannot push it to the top'
);
select results_eq(
  $$select tag from public.trending_hashtags where city = 'kota' order by rank$$,
  $$values ('rent')$$,
  'each city has its own list, from the last 7 days'
);
select throws_ok(
  $$insert into public.trending_hashtags (city, rank, tag, author_count) values ('jaipur', 1, 'spam', 99)$$,
  '42501', null,
  'people cannot change the trending list'
);

reset role;
update public.profiles set deleted_at = now() where id = 'b0000000-0000-0000-0000-000000000002';
select private.refresh_trending_hashtags();
set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select is((select count(*) from public.post_hashtags where tag = 'rent'), 1::bigint, 'tags of a deleted account''s posts disappear at once');
select results_eq(
  $$select tag, author_count from public.trending_hashtags where city = 'jaipur' and tag = 'plots'$$,
  $$values ('plots', 1)$$,
  'a deleted account no longer counts towards trending'
);

set local role anon;
select is((select count(*) from public.trending_hashtags), 0::bigint, 'people who are not signed in see no trending list');

select * from finish();
rollback;
