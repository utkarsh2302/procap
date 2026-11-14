-- Posts and short updates (plan Task 2.1): one table for both, read newest first in pages of 10.

create table public.posts (
  -- uuid, so events can point at a post (events.subject_id is a uuid).
  id uuid primary key default gen_random_uuid(),
  -- References profiles, not auth.users: only people who finished setup can post, and the feed reads the author's
  -- name and photo through this link.
  author_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  -- 'short_update' is the tweet-style text post from the PRD; same engine, shown the same way for now.
  kind text not null default 'post' check (kind in ('post', 'short_update')),
  body text not null check (char_length(body) between 1 and 2000 and btrim(body) <> ''),
  created_at timestamptz not null default now()
);

-- The feed's sort order and cursor: (created_at, id), newest first.
create index posts_feed_idx on public.posts (created_at desc, id desc);
create index posts_author_idx on public.posts (author_id, created_at desc);

alter table public.posts enable row level security;

-- People choose only what they write; the author is always the signed-in person.
revoke insert, update, delete on public.posts from anon, authenticated;
grant insert (kind, body) on public.posts to authenticated;

-- Profiles' own policy already hides deleted accounts, so their posts disappear with them.
-- (deleted_at itself is not readable by signed-in people, so it cannot be checked here.)
create policy "Signed-in people see posts by people whose profile they can see"
  on public.posts for select to authenticated
  using (exists (select 1 from public.profiles p where p.id = posts.author_id));

create policy "People post as themselves"
  on public.posts for insert to authenticated
  with check (author_id = (select auth.uid()));
