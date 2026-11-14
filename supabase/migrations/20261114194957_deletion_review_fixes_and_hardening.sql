-- Fixes from the account deletion security review, and hardening from the security pass (Task 11.1).

-- 1. Deleting an account signs it out on every phone (refresh tokens go with their sessions); what is left is at most
--    the current access token's lifetime.
create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.profiles set deleted_at = now() where id = (select auth.uid()) and deleted_at is null;
  delete from auth.sessions where user_id = (select auth.uid());
end;
$$;

-- 2. A deleted account cannot send chat messages (its posts and comments were already hidden by profile rules).
drop policy "Members send messages as themselves" on public.messages;
create policy "Members with a live account send messages as themselves"
  on public.messages for insert to authenticated
  with check (
    sender_id = (select auth.uid())
    and private.is_conversation_member(conversation_id)
    and exists (select 1 from public.profiles p where p.id = (select auth.uid()))
  );

-- 3. Nobody is notified about something a deleted account did.
create or replace function private.notify(target_user uuid, kind text, payload jsonb default '{}', actor_id uuid default null, subject_id uuid default null)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
begin
  if target_user is null or target_user = actor_id
     or not exists (select 1 from public.profiles p where p.id = target_user and p.deleted_at is null)
     or (actor_id is not null and not exists (select 1 from public.profiles p where p.id = notify.actor_id and p.deleted_at is null))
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

-- 4. Removal for good: the person's last message no longer lingers as a chat's preview, heirs are live members, and a
--    group left with no one in it goes away with its name and description (see the triggers below).
create or replace function private.purge_deleted_accounts()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  purged integer;
begin
  -- Before the delete: afterwards last_sender_id is already empty and the link to the person is lost.
  update public.conversations c set last_message_preview = '', last_message_kind = 'text'
  from public.profiles p
  where p.id = c.last_sender_id and p.deleted_at < now() - interval '30 days';
  delete from auth.users u
  using public.profiles p
  where p.id = u.id and p.deleted_at < now() - interval '30 days';
  get diagnostics purged = row_count;
  -- A group whose last admin was removed hands admin to its longest-standing live member, as when an admin leaves.
  update public.conversation_members m set role = 'admin'
  from (
    select distinct on (cm.conversation_id) cm.conversation_id, cm.user_id
    from public.conversation_members cm
    join public.conversations c on c.id = cm.conversation_id and c.kind = 'group'
    join public.profiles p on p.id = cm.user_id and p.deleted_at is null
    where not exists (select 1 from public.conversation_members a where a.conversation_id = cm.conversation_id and a.role = 'admin')
    order by cm.conversation_id, cm.joined_at, cm.user_id
  ) heir
  where m.conversation_id = heir.conversation_id and m.user_id = heir.user_id;
  update public.community_group_members m set role = 'admin'
  from (
    select distinct on (gm.group_id) gm.group_id, gm.user_id
    from public.community_group_members gm
    join public.profiles p on p.id = gm.user_id and p.deleted_at is null
    where gm.role = 'member'
      and not exists (select 1 from public.community_group_members a where a.group_id = gm.group_id and a.role = 'admin')
    order by gm.group_id, gm.joined_at, gm.user_id
  ) heir
  where m.group_id = heir.group_id and m.user_id = heir.user_id;
  return purged;
end;
$$;

-- A group (or group chat) with nobody left in it is removed, however the last person went (left, removed by an
-- admin, account removed). Removed members do not count: they cannot see it.
create function private.remove_empty_community_group()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.community_groups g
  where g.id = old.group_id
    and not exists (select 1 from public.community_group_members m where m.group_id = g.id and m.role <> 'removed');
  return null;
end;
$$;

create trigger community_group_members_remove_empty after delete or update of role on public.community_group_members
  for each row execute function private.remove_empty_community_group();

create function private.remove_empty_group_chat()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.conversations c
  where c.id = old.conversation_id and c.kind = 'group'
    and not exists (select 1 from public.conversation_members m where m.conversation_id = c.id);
  return null;
end;
$$;

create trigger conversation_members_remove_empty after delete on public.conversation_members
  for each row execute function private.remove_empty_group_chat();

revoke execute on function private.remove_empty_community_group (), private.remove_empty_group_chat () from public;

-- 5. Security pass: the API's roles never empty tables (TRUNCATE), today or in tables made later.
revoke truncate on all tables in schema public from anon, authenticated;
alter default privileges for role postgres in schema public revoke truncate on tables from anon, authenticated;
