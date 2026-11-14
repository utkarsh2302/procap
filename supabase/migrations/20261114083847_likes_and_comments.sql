-- Likes and comments (plan Task 2.3). Counts live on the post row, kept by triggers, so the feed never counts
-- rows while someone waits.

alter table public.posts
  add column like_count integer not null default 0 check (like_count >= 0),
  add column comment_count integer not null default 0 check (comment_count >= 0);

-------------------------------------------------------------------------------
-- post_likes: one row per person who likes a post.
-------------------------------------------------------------------------------
create table public.post_likes (
  post_id uuid not null references public.posts (id) on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  -- One like per person per post; also the index for "did I like this post?" in the feed.
  primary key (post_id, user_id)
);

create index post_likes_user_idx on public.post_likes (user_id, created_at desc);

alter table public.post_likes enable row level security;

revoke insert, update, delete on public.post_likes from anon, authenticated;
grant insert (post_id) on public.post_likes to authenticated;
grant delete on public.post_likes to authenticated;

-- Who liked a post is not shown yet, so people read only their own likes (the feed's "liked by me").
create policy "People see their own likes"
  on public.post_likes for select to authenticated
  using (user_id = (select auth.uid()));

create policy "People like posts they can see, as themselves"
  on public.post_likes for insert to authenticated
  with check (user_id = (select auth.uid()) and exists (select 1 from public.posts p where p.id = post_likes.post_id));

create policy "People take back their own likes"
  on public.post_likes for delete to authenticated
  using (user_id = (select auth.uid()));

-------------------------------------------------------------------------------
-- post_comments: comments on a post, and replies to them (one level deep, like Facebook).
-------------------------------------------------------------------------------
create table public.post_comments (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts (id) on delete cascade,
  -- Null for a top-level comment; otherwise the top-level comment this replies to.
  parent_id uuid references public.post_comments (id) on delete cascade,
  author_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  body text not null check (char_length(body) between 1 and 1000 and btrim(body) <> ''),
  reply_count integer not null default 0 check (reply_count >= 0),
  created_at timestamptz not null default now()
);

-- Comments read oldest first, like a conversation, by a (created_at, id) cursor.
create index post_comments_thread_idx on public.post_comments (post_id, created_at, id) where parent_id is null;
create index post_comments_replies_idx on public.post_comments (parent_id, created_at, id) where parent_id is not null;
create index post_comments_author_idx on public.post_comments (author_id);

alter table public.post_comments enable row level security;

revoke insert, update, delete on public.post_comments from anon, authenticated;
grant insert (post_id, parent_id, body) on public.post_comments to authenticated;

-- Whether a reply may hang off [comment]: it must be a top-level comment of the same post.
-- A function, because a policy on post_comments cannot read post_comments itself (Postgres sees recursion).
create function private.is_top_level_comment_of(comment uuid, post uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$ select exists (select 1 from public.post_comments c where c.id = comment and c.post_id = post and c.parent_id is null); $$;

revoke execute on function private.is_top_level_comment_of (uuid, uuid) from public;
grant execute on function private.is_top_level_comment_of (uuid, uuid) to authenticated;

-- Hidden with the post, and with the author's account when it is deleted (profiles' policy hides it).
create policy "Signed-in people see comments on posts they can see, by people they can see"
  on public.post_comments for select to authenticated
  using (
    exists (select 1 from public.posts p where p.id = post_comments.post_id)
    and exists (select 1 from public.profiles a where a.id = post_comments.author_id)
  );

create policy "People comment as themselves on posts they can see; replies answer a top-level comment of that post"
  on public.post_comments for insert to authenticated
  with check (
    author_id = (select auth.uid())
    and exists (select 1 from public.posts p where p.id = post_comments.post_id)
    and (parent_id is null or private.is_top_level_comment_of(parent_id, post_id))
  );

-------------------------------------------------------------------------------
-- Counts. Each change is `count = count ± 1` in one UPDATE, which locks the row, so two likes at the same moment
-- both count. People cannot update posts or comments, so these run with the owner's rights.
-- ponytail: one hot row per viral post; batch the counts in a job if a single post gets thousands of likes a minute.
-------------------------------------------------------------------------------
create function private.count_post_like()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    update public.posts set like_count = like_count + 1 where id = new.post_id;
  else
    update public.posts set like_count = like_count - 1 where id = old.post_id;
  end if;
  return null;
end;
$$;

create trigger post_likes_count after insert or delete on public.post_likes
  for each row execute function private.count_post_like();

create function private.count_post_comment()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    update public.posts set comment_count = comment_count + 1 where id = new.post_id;
    update public.post_comments set reply_count = reply_count + 1 where id = new.parent_id;
  else
    update public.posts set comment_count = comment_count - 1 where id = old.post_id;
    update public.post_comments set reply_count = reply_count - 1 where id = old.parent_id;
  end if;
  return null;
end;
$$;

create trigger post_comments_count after insert or delete on public.post_comments
  for each row execute function private.count_post_comment();

revoke execute on function private.count_post_like () from public;
revoke execute on function private.count_post_comment () from public;
