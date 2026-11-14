-- Fix from the group chat security review: people added to a group could read its whole history, including messages
-- from before they joined or from while they were out of it. Like WhatsApp, group members now read only messages
-- sent since they (last) joined; a re-added member gets a new joined_at, so the time they were out stays hidden.
-- Direct chats are unchanged (both people are there from the first message).

create function private.can_read_message(conversation uuid, sent_at timestamptz)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.conversation_members m
    join public.conversations c on c.id = m.conversation_id
    where m.conversation_id = conversation and m.user_id = (select auth.uid())
      and (c.kind = 'direct' or sent_at >= m.joined_at)
  );
$$;

revoke execute on function private.can_read_message (uuid, timestamptz) from public;
grant execute on function private.can_read_message (uuid, timestamptz) to authenticated;

drop policy "Members read their conversations' messages" on public.messages;
create policy "Members read their conversations' messages, in groups only since they joined"
  on public.messages for select to authenticated
  using (private.can_read_message(conversation_id, created_at));

-- The chat list hides a group's last message from before the reader joined.
create or replace function public.my_chats(before_at timestamptz default null, before_id uuid default null)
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
  select c.id, c.kind, c.title, other.user_id, p.full_name, p.avatar_path, c.last_message_at,
    case when c.kind = 'group' and c.last_message_at < mine.joined_at then '' else c.last_message_preview end,
    case when c.kind = 'group' and c.last_message_at < mine.joined_at then null else c.last_sender_id end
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
