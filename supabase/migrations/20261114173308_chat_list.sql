-- The chat list (plan Task 4.1): the signed-in person's chats that have messages, newest first, 20 at a time,
-- by a (last_message_at, id) cursor. A function, so the query starts from the person's own memberships (indexed)
-- instead of checking membership on every conversation. Security invoker: row-level security still applies.
create function public.my_chats(before_at timestamptz default null, before_id uuid default null)
returns table (
  conversation_id uuid,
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
  select c.id, other.user_id, p.full_name, p.avatar_path, c.last_message_at, c.last_message_preview, c.last_sender_id
  from public.conversation_members mine
  join public.conversations c on c.id = mine.conversation_id
  join public.conversation_members other on other.conversation_id = c.id and other.user_id <> mine.user_id
  join public.profiles p on p.id = other.user_id
  where mine.user_id = (select auth.uid())
    and c.last_message_at is not null
    and (before_at is null or (c.last_message_at, c.id) < (before_at, before_id))
  order by c.last_message_at desc, c.id desc
  limit 20;
$$;

revoke execute on function public.my_chats (timestamptz, uuid) from public, anon;
grant execute on function public.my_chats (timestamptz, uuid) to authenticated;
