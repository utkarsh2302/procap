-- Groups and discussion threads (plan Task 5.4): open groups and sub-groups, threads sorted by upvotes, replies, and
-- group admins who remove threads and members. Called "community groups" here to keep them apart from group chats.

create table public.community_groups (
  id uuid primary key default gen_random_uuid(),
  -- A sub-group sits under one group (one level, like topics inside a group).
  parent_id uuid references public.community_groups (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 80 and name ~ '[^[:space:]]'),
  description text check (char_length(description) between 1 and 500 and description ~ '[^[:space:]]'),
  city text not null check (city ~ '^[a-z][a-z_]{1,39}$'),
  created_by uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  member_count integer not null default 0 check (member_count >= 0),
  created_at timestamptz not null default now()
);

-- Finding groups: a city's biggest first; a group's sub-groups.
create index community_groups_city_idx on public.community_groups (city, member_count desc, id) where parent_id is null;
create index community_groups_parent_idx on public.community_groups (parent_id, member_count desc, id) where parent_id is not null;

create table public.community_group_members (
  group_id uuid not null references public.community_groups (id) on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  -- 'removed': taken out by an admin; kept so they cannot simply join again.
  role text not null default 'member' check (role in ('member', 'admin', 'removed')),
  joined_at timestamptz not null default now(),
  primary key (group_id, user_id)
);

create index community_group_members_user_idx on public.community_group_members (user_id, joined_at desc);

create table public.group_threads (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.community_groups (id) on delete cascade,
  author_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  title text not null check (char_length(title) between 1 and 150 and title ~ '[^[:space:]]'),
  body text check (char_length(body) between 1 and 4000 and body ~ '[^[:space:]]'),
  upvote_count integer not null default 0 check (upvote_count >= 0),
  reply_count integer not null default 0 check (reply_count >= 0),
  -- Set when a group admin removes the thread: it disappears for everyone.
  removed_at timestamptz,
  created_at timestamptz not null default now()
);

-- Top threads of a group (most upvoted first), by an (upvote_count, id) cursor.
create index group_threads_top_idx on public.group_threads (group_id, upvote_count desc, id desc) where removed_at is null;
create index group_threads_author_idx on public.group_threads (author_id, created_at desc);

create table public.group_thread_upvotes (
  thread_id uuid not null references public.group_threads (id) on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (thread_id, user_id)
);

create table public.group_thread_replies (
  id uuid primary key default gen_random_uuid(),
  thread_id uuid not null references public.group_threads (id) on delete cascade,
  author_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  body text not null check (char_length(body) between 1 and 2000 and body ~ '[^[:space:]]'),
  created_at timestamptz not null default now()
);

create index group_thread_replies_thread_idx on public.group_thread_replies (thread_id, created_at, id);
create index group_thread_replies_author_idx on public.group_thread_replies (author_id, created_at desc);

-------------------------------------------------------------------------------
-- Who is who
-------------------------------------------------------------------------------
-- The signed-in person's role in a group: 'member', 'admin', 'removed', or null if not in it.
create function private.community_role(community uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select m.role from public.community_group_members m
  where m.group_id = community and m.user_id = (select auth.uid());
$$;

revoke execute on function private.community_role (uuid) from public;
grant execute on function private.community_role (uuid) to authenticated;

-------------------------------------------------------------------------------
-- Row-level security
-------------------------------------------------------------------------------
alter table public.community_groups enable row level security;
alter table public.community_group_members enable row level security;
alter table public.group_threads enable row level security;
alter table public.group_thread_upvotes enable row level security;
alter table public.group_thread_replies enable row level security;

revoke insert, update, delete on public.community_groups, public.community_group_members, public.group_threads,
  public.group_thread_upvotes, public.group_thread_replies from anon, authenticated;

-- Groups: everyone signed in can find them; created only through create_community_group().
create policy "Signed-in people see groups"
  on public.community_groups for select to authenticated using (true);

-- Members: members see who else is in the group (not who was removed).
create policy "Members see a group's members"
  on public.community_group_members for select to authenticated
  using (private.community_role(group_id) in ('member', 'admin') and role <> 'removed' or user_id = (select auth.uid()));

-- Threads and replies: members read and write them; removed threads are gone for everyone.
grant insert (group_id, title, body) on public.group_threads to authenticated;
create policy "Members read a group's threads"
  on public.group_threads for select to authenticated
  using (removed_at is null and private.community_role(group_id) in ('member', 'admin')
         and exists (select 1 from public.profiles p where p.id = author_id));
create policy "Members start threads as themselves"
  on public.group_threads for insert to authenticated
  with check (author_id = (select auth.uid()) and private.community_role(group_id) in ('member', 'admin'));

grant insert (thread_id), delete on public.group_thread_upvotes to authenticated;
create policy "People see their own upvotes"
  on public.group_thread_upvotes for select to authenticated using (user_id = (select auth.uid()));
create policy "Members upvote threads they can read, as themselves"
  on public.group_thread_upvotes for insert to authenticated
  with check (user_id = (select auth.uid()) and exists (select 1 from public.group_threads t where t.id = thread_id));
create policy "People take back their own upvotes"
  on public.group_thread_upvotes for delete to authenticated using (user_id = (select auth.uid()));

grant insert (thread_id, body) on public.group_thread_replies to authenticated;
create policy "Members read replies on threads they can read"
  on public.group_thread_replies for select to authenticated
  using (exists (select 1 from public.group_threads t where t.id = thread_id)
         and exists (select 1 from public.profiles p where p.id = author_id));
create policy "Members reply as themselves on threads they can read"
  on public.group_thread_replies for insert to authenticated
  with check (author_id = (select auth.uid()) and exists (select 1 from public.group_threads t where t.id = thread_id));

-------------------------------------------------------------------------------
-- Counts kept by the server
-------------------------------------------------------------------------------
create function private.count_community_member()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- Only members and admins count; a removal turns a counted row into an uncounted one.
  update public.community_groups set member_count = member_count
    + case when tg_op in ('INSERT', 'UPDATE') and new.role <> 'removed' then 1 else 0 end
    - case when tg_op in ('DELETE', 'UPDATE') and old.role <> 'removed' then 1 else 0 end
  where id = coalesce(new.group_id, old.group_id);
  return null;
end;
$$;

create trigger community_group_members_count after insert or update of role or delete on public.community_group_members
  for each row execute function private.count_community_member();

create function private.count_thread_upvote()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.group_threads set upvote_count = upvote_count + case when tg_op = 'INSERT' then 1 else -1 end
  where id = coalesce(new.thread_id, old.thread_id);
  return null;
end;
$$;

create trigger group_thread_upvotes_count after insert or delete on public.group_thread_upvotes
  for each row execute function private.count_thread_upvote();

create function private.count_thread_reply()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.group_threads set reply_count = reply_count + case when tg_op = 'INSERT' then 1 else -1 end
  where id = coalesce(new.thread_id, old.thread_id);
  return null;
end;
$$;

create trigger group_thread_replies_count after insert or delete on public.group_thread_replies
  for each row execute function private.count_thread_reply();

revoke execute on function private.count_community_member (), private.count_thread_upvote (), private.count_thread_reply () from public;

-------------------------------------------------------------------------------
-- Actions
-------------------------------------------------------------------------------
-- Creates a group (or, with [parent], a sub-group of a group the person is in) in the person's city, with them as admin.
create function public.create_community_group(name text, description text default null, parent uuid default null)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  community uuid;
begin
  if parent is not null and coalesce(private.community_role(parent), 'removed') = 'removed' then
    raise exception 'not_a_member';
  end if;
  insert into public.community_groups (parent_id, name, description, city, created_by)
    select parent, name, description, p.city, me from public.profiles p where p.id = me and p.deleted_at is null
    returning id into community;
  if community is null then
    raise exception 'person_not_found';
  end if;
  insert into public.community_group_members (group_id, user_id, role) values (community, me, 'admin');
  return community;
end;
$$;

-- Joins a group (a sub-group needs its group first). Someone an admin removed cannot join again.
create function public.join_community_group(community uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  parent uuid;
begin
  select parent_id into parent from public.community_groups where id = community;
  if not found then
    raise exception 'group_not_found';
  end if;
  if private.community_role(community) = 'removed' then
    raise exception 'removed_from_group';
  end if;
  if parent is not null and coalesce(private.community_role(parent), 'removed') = 'removed' then
    raise exception 'not_a_member';
  end if;
  insert into public.community_group_members (group_id, user_id) values (community, auth.uid()) on conflict do nothing;
end;
$$;

-- Leaves a group. A last admin leaving hands admin to the longest-standing member.
create function public.leave_community_group(community uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.community_group_members where group_id = community and user_id = auth.uid() and role <> 'removed';
  if not exists (select 1 from public.community_group_members where group_id = community and role = 'admin') then
    update public.community_group_members set role = 'admin'
    where group_id = community and user_id = (
      select user_id from public.community_group_members where group_id = community and role = 'member'
      order by joined_at, user_id limit 1);
  end if;
end;
$$;

-- Admins only: removes a member (they cannot rejoin) or a thread (it disappears for everyone).
create function public.remove_community_member(community uuid, person uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if private.community_role(community) is distinct from 'admin' then
    raise exception 'not_admin';
  end if;
  if person = auth.uid() then
    raise exception 'invalid_person';
  end if;
  update public.community_group_members set role = 'removed' where group_id = community and user_id = person;
end;
$$;

create function public.remove_group_thread(thread uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if private.community_role((select group_id from public.group_threads where id = thread)) is distinct from 'admin' then
    raise exception 'not_admin';
  end if;
  update public.group_threads set removed_at = now() where id = thread and removed_at is null;
end;
$$;

revoke execute on function public.create_community_group (text, text, uuid), public.join_community_group (uuid),
  public.leave_community_group (uuid), public.remove_community_member (uuid, uuid), public.remove_group_thread (uuid)
  from public, anon;
grant execute on function public.create_community_group (text, text, uuid), public.join_community_group (uuid),
  public.leave_community_group (uuid), public.remove_community_member (uuid, uuid), public.remove_group_thread (uuid)
  to authenticated;

create trigger community_groups_rate_limit before insert on public.community_groups
  for each row execute function private.enforce_rate_limit('created_by', '5', '1 day');
create trigger group_threads_rate_limit before insert on public.group_threads
  for each row execute function private.enforce_rate_limit('author_id', '20', '1 hour');
create trigger group_thread_replies_rate_limit before insert on public.group_thread_replies
  for each row execute function private.enforce_rate_limit('author_id', '60', '1 hour');
