-- Group chats with admins, and delivered/read ticks (plan Task 4.4).

-------------------------------------------------------------------------------
-- Groups
-------------------------------------------------------------------------------
alter table public.conversations
  drop constraint conversations_kind_check,
  add constraint conversations_kind_check check (kind in ('direct', 'group')),
  add column title text check (char_length(title) between 1 and 80 and title ~ '[^[:space:]]'),
  add constraint conversations_title_check_kind check ((kind = 'group') = (title is not null));

alter table public.conversation_members
  add column role text not null default 'member' check (role in ('member', 'admin')),
  -- Ticks: the newest message time this member's phone has received, and has shown on screen.
  add column delivered_up_to timestamptz,
  add column read_up_to timestamptz;

-- Up to this many people in a group, like WhatsApp's early limit.
create function private.check_group_size(conversation uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select count(*) from public.conversation_members where conversation_id = conversation) > 256 then
    raise exception 'group_full';
  end if;
end;
$$;

revoke execute on function private.check_group_size (uuid) from public;

create function private.is_group_admin(conversation uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.conversation_members m
    join public.conversations c on c.id = m.conversation_id and c.kind = 'group'
    where m.conversation_id = conversation and m.user_id = (select auth.uid()) and m.role = 'admin'
  );
$$;

revoke execute on function private.is_group_admin (uuid) from public;

-- Creates a group with the signed-in person as admin and [people] (their connections only) as members.
create function public.create_group(title text, people uuid[])
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  conversation uuid;
begin
  if me is null or coalesce(cardinality(people), 0) = 0 then
    raise exception 'invalid_group';
  end if;
  if exists (select 1 from unnest(people) person where person = me or not private.are_connected(me, person)) then
    raise exception 'not_connected';
  end if;
  insert into public.conversations (kind, title, created_by) values ('group', title, me) returning id into conversation;
  insert into public.conversation_members (conversation_id, user_id, role) values (conversation, me, 'admin');
  insert into public.conversation_members (conversation_id, user_id)
    select conversation, person from (select distinct unnest(people) as person) chosen
    join public.profiles p on p.id = chosen.person and p.deleted_at is null;
  perform private.check_group_size(conversation);
  return conversation;
end;
$$;

-- An admin adds their connections to the group.
create function public.add_group_members(conversation uuid, people uuid[])
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  if not private.is_group_admin(conversation) then
    raise exception 'not_admin';
  end if;
  if exists (select 1 from unnest(people) person where person = me or not private.are_connected(me, person)) then
    raise exception 'not_connected';
  end if;
  insert into public.conversation_members (conversation_id, user_id)
    select conversation, person from (select distinct unnest(people) as person) chosen
    join public.profiles p on p.id = chosen.person and p.deleted_at is null
    on conflict do nothing;
  perform private.check_group_size(conversation);
end;
$$;

-- An admin removes someone, or anyone leaves (person = themselves). The last admin to leave hands admin to the
-- longest-standing member, so a group always has one.
create function public.remove_group_member(conversation uuid, person uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  if not exists (select 1 from public.conversations where id = conversation and kind = 'group') then
    raise exception 'not_a_group';
  end if;
  if person <> me and not private.is_group_admin(conversation) then
    raise exception 'not_admin';
  end if;
  delete from public.conversation_members where conversation_id = conversation and user_id = person;
  if not exists (select 1 from public.conversation_members where conversation_id = conversation and role = 'admin') then
    update public.conversation_members set role = 'admin'
    where conversation_id = conversation
      and user_id = (select user_id from public.conversation_members where conversation_id = conversation order by joined_at, user_id limit 1);
  end if;
end;
$$;

-------------------------------------------------------------------------------
-- Ticks
-------------------------------------------------------------------------------
-- The reader's phone has received every message of [conversation] up to [up_to] (delivered), and, with
-- [shown], put them on screen (read). Times only move forward. Members of the chat see the change live.
create function public.mark_chat_seen(conversation uuid, up_to timestamptz, shown boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  delivered timestamptz;
  read timestamptz;
begin
  -- Never past the newest message, so a wrong phone clock cannot mark future messages as read.
  up_to := least(up_to, (select last_message_at from public.conversations where id = conversation));
  if up_to is null then
    return; -- no messages yet
  end if;
  update public.conversation_members
  set delivered_up_to = greatest(delivered_up_to, up_to),
      read_up_to = case when shown then greatest(read_up_to, up_to) else read_up_to end
  where conversation_id = conversation and user_id = me
    and (delivered_up_to is null or delivered_up_to < up_to or (shown and (read_up_to is null or read_up_to < up_to)))
  returning delivered_up_to, read_up_to into delivered, read;
  if found then
    perform realtime.send(
      jsonb_build_object('user_id', me, 'delivered_up_to', delivered, 'read_up_to', read),
      'receipt',
      'conversation:' || conversation,
      true
    );
  end if;
end;
$$;

-- When the chat list loads, every chat's messages so far have reached the phone: delivered, not read.
create function public.mark_chats_delivered()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.mark_chat_seen(m.conversation_id, c.last_message_at, false)
  from public.conversation_members m
  join public.conversations c on c.id = m.conversation_id
  where m.user_id = (select auth.uid())
    and c.last_message_at is not null
    and (m.delivered_up_to is null or m.delivered_up_to < c.last_message_at);
end;
$$;

-------------------------------------------------------------------------------
-- The chat list, now with groups (their name instead of the other person).
-------------------------------------------------------------------------------
drop function public.my_chats (timestamptz, uuid);
create function public.my_chats(before_at timestamptz default null, before_id uuid default null)
returns table (
  conversation_id uuid,
  kind text,
  title text,
  other_person_id uuid,
  other_name text,
  other_photo_path text,
  last_message_at timestamptz,
  last_message_preview text,
  last_sender_id uuid
)
language sql
stable
security invoker
set search_path = ''
as $$
  select c.id, c.kind, c.title, other.user_id, p.full_name, p.avatar_path, c.last_message_at, c.last_message_preview, c.last_sender_id
  from public.conversation_members mine
  join public.conversations c on c.id = mine.conversation_id
  left join public.conversation_members other
    on c.kind = 'direct' and other.conversation_id = c.id and other.user_id <> mine.user_id
  left join public.profiles p on p.id = other.user_id
  where mine.user_id = (select auth.uid())
    and c.last_message_at is not null
    -- A direct chat whose other person deleted their account drops out of the list.
    and (c.kind = 'group' or p.id is not null)
    and (before_at is null or (c.last_message_at, c.id) < (before_at, before_id))
  order by c.last_message_at desc, c.id desc
  limit 20;
$$;

revoke execute on function public.create_group (text, uuid[]), public.add_group_members (uuid, uuid[]),
  public.remove_group_member (uuid, uuid), public.mark_chat_seen (uuid, timestamptz, boolean),
  public.mark_chats_delivered (), public.my_chats (timestamptz, uuid)
  from public, anon;
grant execute on function public.create_group (text, uuid[]), public.add_group_members (uuid, uuid[]),
  public.remove_group_member (uuid, uuid), public.mark_chat_seen (uuid, timestamptz, boolean),
  public.mark_chats_delivered (), public.my_chats (timestamptz, uuid)
  to authenticated;

-- New groups count with new chats against the 30-an-hour limit (the conversations trigger).
-- ponytail: Realtime checks channel access when a phone joins, so someone removed from a group keeps receiving its
-- live messages until their connection rejoins (next app start or hourly token refresh). They can no longer read the
-- history or send. Close this with a server-side kick when Realtime offers one, or a per-member channel.
