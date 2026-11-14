-- Notifications (plan Task 7.1): notify() writes the in-app notification; likes, comments, replies and connection
-- requests call it. Push delivery joins when Firebase is set up (Task 4.2): it will send rows not yet pushed.

-- Who caused it (shown with their photo and name) and what it is about (where tapping it goes).
alter table public.notifications
  add column actor_id uuid references public.profiles (id) on delete cascade,
  add column subject_id uuid;

-- Unread count for the bell badge.
create index notifications_unread_idx on public.notifications (user_id) where read_at is null;

-------------------------------------------------------------------------------
-- Settings: one switch per kind, on unless turned off.
-------------------------------------------------------------------------------
create table public.notification_settings (
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  kind text not null check (kind ~ '^[a-z][a-z_]{1,59}$'),
  enabled boolean not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, kind)
);

alter table public.notification_settings enable row level security;
revoke insert, update, delete on public.notification_settings from anon, authenticated;
grant insert (kind, enabled), update (enabled) on public.notification_settings to authenticated;

create policy "People see their own notification settings"
  on public.notification_settings for select to authenticated
  using (user_id = (select auth.uid()));
create policy "People add their own notification settings"
  on public.notification_settings for insert to authenticated
  with check (user_id = (select auth.uid()));
create policy "People change their own notification settings"
  on public.notification_settings for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-------------------------------------------------------------------------------
-- notify(): the one way to notify someone (shared with Rashika's features).
-------------------------------------------------------------------------------
-- Notifies [target_user] of [kind] (for example 'post_liked'), caused by [actor_id], about [subject_id], with any extra
-- [payload]. Returns whether a notification was written. It is not written when:
--   the target caused it themselves, or their account is deleted;
--   they turned this kind off;
--   the same actor already caused the same kind about the same thing in the last day (like, unlike, like again);
--   they already had 20 notifications in the last day (PRD: a daily limit so the app is never a nuisance).
-- For server code only (triggers and server functions); the API cannot call it.
create function private.notify(target_user uuid, kind text, payload jsonb default '{}', actor_id uuid default null, subject_id uuid default null)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
begin
  if target_user is null or target_user = actor_id
     or not exists (select 1 from public.profiles p where p.id = target_user and p.deleted_at is null)
     or exists (select 1 from public.notification_settings s where s.user_id = target_user and s.kind = notify.kind and not s.enabled)
     or exists (
       select 1 from public.notifications n
       where n.user_id = target_user and n.kind = notify.kind and n.created_at > now() - interval '1 day'
         and n.actor_id is not distinct from notify.actor_id and n.subject_id is not distinct from notify.subject_id
     )
     or (select count(*) from (select 1 from public.notifications n
         where n.user_id = target_user and n.created_at > now() - interval '1 day' limit 20) recent) >= 20
  then
    return false;
  end if;
  insert into public.notifications (user_id, kind, payload, actor_id, subject_id)
    values (target_user, kind, payload, actor_id, subject_id);
  return true;
end;
$$;

revoke execute on function private.notify (uuid, text, jsonb, uuid, uuid) from public;

-------------------------------------------------------------------------------
-- What notifies
-------------------------------------------------------------------------------
create function private.notify_post_liked()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.notify((select author_id from public.posts where id = new.post_id), 'post_liked',
    actor_id => new.user_id, subject_id => new.post_id);
  return null;
end;
$$;

create trigger post_likes_notify after insert on public.post_likes
  for each row execute function private.notify_post_liked();

-- A comment notifies the post's author; a reply notifies the comment's author.
create function private.notify_post_commented()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.parent_id is null then
    perform private.notify((select author_id from public.posts where id = new.post_id), 'post_commented',
      actor_id => new.author_id, subject_id => new.post_id);
  else
    perform private.notify((select author_id from public.post_comments where id = new.parent_id), 'comment_replied',
      actor_id => new.author_id, subject_id => new.post_id);
  end if;
  return null;
end;
$$;

create trigger post_comments_notify after insert on public.post_comments
  for each row execute function private.notify_post_commented();

-- A new pending request notifies the person asked; accepting notifies the person who asked. A request recreated as
-- declined (asking again after cancelling a declined one) notifies nobody, so the decline stays hidden.
create function private.notify_connection()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' and new.status = 'pending' then
    perform private.notify(new.addressee_id, 'connection_requested', actor_id => new.requester_id);
  elsif tg_op = 'UPDATE' and old.status = 'pending' and new.status = 'accepted' then
    perform private.notify(new.requester_id, 'connection_accepted', actor_id => new.addressee_id);
  end if;
  return null;
end;
$$;

create trigger connections_notify after insert or update of status on public.connections
  for each row execute function private.notify_connection();

revoke execute on function private.notify_post_liked (), private.notify_post_commented (), private.notify_connection () from public;
