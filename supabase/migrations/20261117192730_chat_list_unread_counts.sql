-- The chat list shows how many messages each chat has that the reader has not seen, like WhatsApp's green bubble:
-- messages from others since the reader's read_up_to (or since joining a group), not hidden by moderation.
-- Counted only up to 100 (the app shows "99+"), so a busy group never makes the list slow; each count walks
-- messages_conversation_idx from the newest message down.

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
  last_message_kind text,
  last_sender_id uuid,
  unread_count integer
)
language sql
stable
security invoker
set search_path = ''
as $$
  select c.id, c.kind, c.title, other.user_id, p.full_name, p.avatar_path, c.last_message_at,
    case when hidden then '' else c.last_message_preview end,
    case when hidden then 'text' else c.last_message_kind end,
    case when hidden then null else c.last_sender_id end,
    (select count(*)::integer from (
      select 1 from public.messages m
      where m.conversation_id = c.id
        and m.sender_id <> mine.user_id
        and m.hidden_at is null
        and m.created_at >= mine.joined_at
        and (mine.read_up_to is null or m.created_at > mine.read_up_to)
      limit 100
    ) unread)
  from public.conversation_members mine
  join public.conversations c on c.id = mine.conversation_id
  -- A group's last message from before the reader joined stays hidden.
  cross join lateral (select c.kind = 'group' and c.last_message_at < mine.joined_at as hidden) h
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
revoke execute on function public.my_chats (timestamptz, uuid) from public, anon;
grant execute on function public.my_chats (timestamptz, uuid) to authenticated;
