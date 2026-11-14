-- Rule-based feed ranking (plan Task 3.4). Posts now; reels join the same scoring when they arrive (Phase 3).

-- The author's city when they posted, so "posts from my city" reads an index instead of joining every author.
-- Set by the server; people cannot choose it.
alter table public.posts add column city text;
update public.posts p set city = pr.city from public.profiles pr where pr.id = p.author_id;

create function private.set_post_city()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.city := (select p.city from public.profiles p where p.id = new.author_id);
  return new;
end;
$$;

revoke execute on function private.set_post_city () from public;

create trigger posts_set_city before insert on public.posts
  for each row execute function private.set_post_city();

-- Left nullable: a post by someone without a profile is refused by the author foreign key, which explains it better.
create index posts_city_feed_idx on public.posts (city, created_at desc);

-- One page (10) of the Home feed for the signed-in person: post ids with their score, best first.
-- Pages are stable: the first page is scored as of now (the server's clock, not the phone's) and returns that time;
-- the client passes it back for every later page, with the last post's score and id as the cursor.
--
-- With the personalised-feed consent, a bounded set of recent candidates (my network's posts from the last 7 days,
-- my city's from the last 3, and the newest 200) is scored:
--   +3 from a connection, +2 from someone I follow, +1 from my city,
--   + ln(1 + likes + 2 × comments) for popularity,
--   − 1 for every 12 hours of age.
-- ponytail: rules scored per request over at most ~1,000 candidates; a precomputed or learned ranking replaces this
-- when the data is there (architecture.md, scaling plan).
--
-- Without that consent (PRD consent table), the feed is plain newest first: the score is the post's time in whole
-- milliseconds. Scores are kept short (9 decimals, or whole milliseconds) so they survive the trip through JSON and
-- back exactly; otherwise the cursor post could compare as "after" itself and show again on the next page.
-- Security definer to read connections' status; it returns only posts every signed-in person may see.
create function public.ranked_feed(as_of timestamptz default null, after_score numeric default null, after_id uuid default null)
returns table (post_id uuid, score numeric, scored_as_of timestamptz)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  my_city text;
begin
  as_of := coalesce(as_of, now());
  select p.city into my_city from public.profiles p where p.id = me and p.deleted_at is null;
  if my_city is null then
    return; -- not signed in, or no live profile
  end if;

  if not private.has_consent(me, 'personalised_feed') then
    return query
      select p.id, floor(extract(epoch from p.created_at) * 1000), as_of
      from public.posts p
      join public.profiles author on author.id = p.author_id and author.deleted_at is null
      where p.created_at <= as_of
        -- The extra bound lets the index scan start at the cursor's millisecond.
        and (after_score is null or p.created_at < 'epoch'::timestamptz + (after_score + 1) * interval '1 millisecond')
        and (after_score is null or (floor(extract(epoch from p.created_at) * 1000), p.id) < (after_score, after_id))
      order by floor(extract(epoch from p.created_at) * 1000) desc, p.id desc
      limit 10;
    return;
  end if;

  return query
    with network as (
      select case when c.requester_id = me then c.addressee_id else c.requester_id end as person, 3.0 as boost
      from public.connections c
      where me in (c.requester_id, c.addressee_id) and c.status = 'accepted'
      union all
      select f.followee_id, 2.0 from public.follows f where f.follower_id = me
    ),
    boosts as (
      select person, sum(boost) as boost from network group by person
    ),
    candidates as (
      (select p.id from public.posts p join boosts b on b.person = p.author_id
       where p.created_at <= as_of and p.created_at > as_of - interval '7 days'
       order by p.created_at desc limit 500)
      union
      (select p.id from public.posts p
       where p.city = my_city and p.created_at <= as_of and p.created_at > as_of - interval '3 days'
       order by p.created_at desc limit 300)
      union
      (select p.id from public.posts p where p.created_at <= as_of order by p.created_at desc, p.id desc limit 200)
    ),
    scored as (
      select p.id,
        (coalesce(b.boost, 0)
          + case when p.city = my_city then 1 else 0 end
          + ln(1 + p.like_count + 2 * p.comment_count)
          - extract(epoch from (as_of - p.created_at)) / 43200.0
        )::numeric(20, 9) as score
      from candidates c
      join public.posts p on p.id = c.id
      join public.profiles author on author.id = p.author_id and author.deleted_at is null
      left join boosts b on b.person = p.author_id
    )
    select s.id, s.score, as_of from scored s
    where after_score is null or (s.score, s.id) < (after_score, after_id)
    order by s.score desc, s.id desc
    limit 10;
end;
$$;

revoke execute on function public.ranked_feed (timestamptz, numeric, uuid) from public, anon;
grant execute on function public.ranked_feed (timestamptz, numeric, uuid) to authenticated;
