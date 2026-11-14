-- Hashtags (plan Task 2.4): tags taken from post text by the server, a page per tag, and a trending list per city
-- rebuilt every hour.

-- The tags in a post's text: lower case, once each, at most 10, each 1 to 50 characters.
-- A tag runs from # to the next space or punctuation mark (underscore allowed), so Hindi tags with vowel signs work.
create function private.extract_hashtags(body text)
returns text[]
language sql
immutable
set search_path = ''
as $$
  select coalesce(array(
    select tag
    from (select distinct lower(match[1]) as tag from regexp_matches(coalesce(body, ''), '#((?:[^[:space:][:punct:]]|_)+)', 'g') as match) tags
    where char_length(tag) <= 50
    order by tag
    limit 10
  ), '{}');
$$;

-------------------------------------------------------------------------------
-- post_hashtags: which tags each post has. Written only by the trigger below.
-------------------------------------------------------------------------------
create table public.post_hashtags (
  post_id uuid not null references public.posts (id) on delete cascade,
  tag text not null check (char_length(tag) between 1 and 50),
  -- The post's time, copied here so a tag page reads newest first from one index, without scanning all posts.
  post_created_at timestamptz not null,
  primary key (post_id, tag)
);

create index post_hashtags_tag_idx on public.post_hashtags (tag, post_created_at desc, post_id desc);
-- The trending job reads the last 7 days.
create index post_hashtags_recent_idx on public.post_hashtags (post_created_at);

alter table public.post_hashtags enable row level security;

revoke insert, update, delete on public.post_hashtags from anon, authenticated;

create policy "Signed-in people see the tags of posts they can see"
  on public.post_hashtags for select to authenticated
  using (exists (select 1 from public.posts p where p.id = post_hashtags.post_id));

-- Posts cannot be edited, so tags are saved once, when the post is made.
create function private.save_post_hashtags()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.post_hashtags (post_id, tag, post_created_at)
  select new.id, tag, new.created_at from unnest(private.extract_hashtags(new.body)) as tag;
  return null;
end;
$$;

create trigger posts_save_hashtags after insert on public.posts
  for each row execute function private.save_post_hashtags();

revoke execute on function private.save_post_hashtags () from public;

-------------------------------------------------------------------------------
-- trending_hashtags: the top 10 tags per city over the last 7 days, rebuilt every hour. Read-only for people.
-------------------------------------------------------------------------------
create table public.trending_hashtags (
  city text not null check (city ~ '^[a-z][a-z_]{1,39}$'),
  rank smallint not null check (rank between 1 and 10),
  tag text not null check (char_length(tag) between 1 and 50),
  -- How many different people used the tag: one person repeating a tag cannot make it trend.
  author_count integer not null check (author_count > 0),
  computed_at timestamptz not null default now(),
  primary key (city, rank)
);

alter table public.trending_hashtags enable row level security;

revoke insert, update, delete on public.trending_hashtags from anon, authenticated;

create policy "Signed-in people see the trending lists"
  on public.trending_hashtags for select to authenticated
  using (true);

-- Replaces every city's list in one transaction, so readers see either the old lists or the new ones.
-- A post counts towards its author's current city. Deleted accounts do not count.
-- ponytail: one pass over a week of tags; move to an incremental count if this takes more than a few seconds.
create function private.refresh_trending_hashtags()
returns void
language sql
security definer
set search_path = ''
as $$
  delete from public.trending_hashtags where true;
  insert into public.trending_hashtags (city, rank, tag, author_count)
  select city, rank, tag, author_count
  from (
    select author.city, h.tag, count(distinct p.author_id)::integer as author_count,
      row_number() over (partition by author.city order by count(distinct p.author_id) desc, h.tag) as rank
    from public.post_hashtags h
    join public.posts p on p.id = h.post_id
    join public.profiles author on author.id = p.author_id and author.deleted_at is null
    where h.post_created_at > now() - interval '7 days'
    group by author.city, h.tag
  ) ranked
  where rank <= 10;
$$;

revoke execute on function private.refresh_trending_hashtags () from public;

select cron.schedule('refresh-trending-hashtags', '0 * * * *', $$select private.refresh_trending_hashtags()$$);
