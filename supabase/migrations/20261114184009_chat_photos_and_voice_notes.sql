-- Photos and voice notes in chat (plan Task 4.3). The file goes to the private chat-media bucket first, then the
-- message row points at it. Text messages are unchanged.

alter table public.messages
  add column kind text not null default 'text' check (kind in ('text', 'photo', 'voice')),
  add column media_path text,
  add column media_width integer check (media_width between 1 and 99999),
  add column media_height integer check (media_height between 1 and 99999),
  add column media_duration_ms integer check (media_duration_ms between 1 and 300000),
  alter column body drop not null,
  -- A text message has text; a photo has its file and size (a caption is optional); a voice note has its file and
  -- length (up to 5 minutes). The file sits in the chat's own folder and is named after the message, so a message
  -- can never point at another chat's file.
  -- (coalesce: a check that comes out unknown would pass, so a missing file must count as false.)
  add constraint messages_kind_check_content check (coalesce(
    case kind
      when 'text' then body is not null and media_path is null
      when 'photo' then media_path = conversation_id || '/' || id || '.jpg' and media_width is not null and media_height is not null
      when 'voice' then media_path = conversation_id || '/' || id || '.m4a' and media_duration_ms is not null and body is null
    end, false));

grant insert (kind, media_path, media_width, media_height, media_duration_ms) on public.messages to authenticated;

-- The chat list says "Photo" or "Voice message" in the reader's language, so it needs the kind, not English text.
alter table public.conversations add column last_message_kind text not null default 'text';

create or replace function private.deliver_message()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.conversations
  set last_message_at = new.created_at, last_message_preview = left(coalesce(new.body, ''), 100),
      last_message_kind = new.kind, last_sender_id = new.sender_id
  where id = new.conversation_id;
  perform realtime.send(
    jsonb_build_object(
      'id', new.id, 'conversation_id', new.conversation_id, 'sender_id', new.sender_id, 'body', new.body,
      'created_at', new.created_at, 'kind', new.kind, 'media_path', new.media_path, 'media_width', new.media_width,
      'media_height', new.media_height, 'media_duration_ms', new.media_duration_ms
    ),
    'message',
    'conversation:' || new.conversation_id,
    true
  );
  return null;
end;
$$;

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
  last_sender_id uuid
)
language sql
stable
security invoker
set search_path = ''
as $$
  select c.id, c.kind, c.title, other.user_id, p.full_name, p.avatar_path, c.last_message_at,
    case when hidden then '' else c.last_message_preview end,
    case when hidden then 'text' else c.last_message_kind end,
    case when hidden then null else c.last_sender_id end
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

-------------------------------------------------------------------------------
-- Storage: private; files live in a folder named after the chat; only its members upload and open them.
-------------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('chat-media', 'chat-media', false, 10485760, array['image/jpeg', 'audio/mp4']);

-- The folder name is checked as a uuid first, so a made-up folder is refused rather than causing an error.
create function private.is_member_of_chat_folder(object_name text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select (storage.foldername(object_name))[1] ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    and private.is_conversation_member(((storage.foldername(object_name))[1])::uuid);
$$;

revoke execute on function private.is_member_of_chat_folder (text) from public;
grant execute on function private.is_member_of_chat_folder (text) to authenticated;

-- shortcut: a file uploaded for a message that then fails to save stays behind; the cleanup job (Task 11.1) removes
-- chat-media files that no message points at.
create policy "Chat members upload into their chat's folder"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'chat-media' and private.is_member_of_chat_folder(name));

-- Opened through short-lived signed links, which need read access.
create policy "Chat members open their chat's files"
  on storage.objects for select to authenticated
  using (bucket_id = 'chat-media' and private.is_member_of_chat_folder(name));
