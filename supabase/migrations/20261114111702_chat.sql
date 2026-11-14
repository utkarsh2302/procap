-- One-to-one chat (plan Task 4.1). Messages are saved here first, then a trigger pushes each one to the chat's
-- private Realtime Broadcast channel, which only its members can join. Clients never broadcast themselves.

-------------------------------------------------------------------------------
-- Monthly partitions, shared by events and messages.
-------------------------------------------------------------------------------
-- Creates this month's partition of public.<parent> and the next `months_ahead` months', if missing.
create function private.create_monthly_partitions(parent text, months_ahead integer default 2)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  month_start timestamptz;
begin
  for month_offset in 0..months_ahead loop
    month_start := date_trunc('month', now(), 'UTC') + make_interval(months => month_offset);
    -- shortcut: if rows for this month ever reach the default partition, this create fails and the
    -- cron run shows the error in cron.job_run_details; move those rows out by hand, then rerun.
    execute format(
      'create table if not exists private.%I partition of public.%I for values from (%L) to (%L)',
      parent || '_' || to_char(month_start at time zone 'UTC', 'YYYY_MM'),
      parent,
      month_start,
      month_start + interval '1 month'
    );
  end loop;
end;
$$;

revoke execute on function private.create_monthly_partitions (text, integer) from public;

create or replace function private.create_event_partitions(months_ahead integer default 2)
returns void
language sql
security definer
set search_path = ''
as $$ select private.create_monthly_partitions('events', months_ahead); $$;

-------------------------------------------------------------------------------
-- conversations and their members
-------------------------------------------------------------------------------
create table public.conversations (
  id uuid primary key default gen_random_uuid(),
  -- 'group' arrives with Task 4.4.
  kind text not null default 'direct' check (kind in ('direct')),
  -- For a direct chat, the two member ids in order, so each pair has exactly one conversation.
  direct_key text unique,
  created_by uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  -- Kept by the message trigger, so the chat list needs no lookup per conversation.
  last_message_at timestamptz,
  last_message_preview text,
  last_sender_id uuid references public.profiles (id) on delete set null
);

create table public.conversation_members (
  conversation_id uuid not null references public.conversations (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (conversation_id, user_id)
);

-- The chat list: a person's conversations. ponytail: sorted per request; fine for hundreds of chats a person,
-- move last_message_at onto this table with an index if lists grow to thousands.
create index conversation_members_user_idx on public.conversation_members (user_id, conversation_id);
create index conversations_created_by_idx on public.conversations (created_by, created_at desc);

alter table public.conversations enable row level security;
alter table public.conversation_members enable row level security;

-- Created only through start_direct_conversation(); nobody edits them directly.
revoke insert, update, delete on public.conversations, public.conversation_members from anon, authenticated;

-- Security definer, so policies on conversation_members can use it without checking themselves again.
create function private.is_conversation_member(conversation uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.conversation_members m
    where m.conversation_id = conversation and m.user_id = (select auth.uid())
  );
$$;

revoke execute on function private.is_conversation_member (uuid) from public;
grant execute on function private.is_conversation_member (uuid) to authenticated;

create policy "Members see their conversations"
  on public.conversations for select to authenticated
  using (private.is_conversation_member(id));

create policy "Members see who else is in their conversations"
  on public.conversation_members for select to authenticated
  using (private.is_conversation_member(conversation_id));

-------------------------------------------------------------------------------
-- messages, split by month like events
-------------------------------------------------------------------------------
create table public.messages (
  -- Made on the phone, so a send retried after a dropped connection is saved once (see the dedupe trigger).
  id uuid not null default gen_random_uuid(),
  conversation_id uuid not null references public.conversations (id) on delete cascade,
  sender_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  body text not null check (char_length(body) between 1 and 4000 and body ~ '[^[:space:]]'),
  created_at timestamptz not null default now(),
  primary key (id, created_at)
) partition by range (created_at);

-- A chat's messages, newest first, by a (created_at, id) cursor.
create index messages_conversation_idx on public.messages (conversation_id, created_at desc, id desc);
-- Posting limits count a sender's recent messages.
create index messages_sender_idx on public.messages (sender_id, created_at desc);

-- Catches rows outside any monthly partition, so an insert never fails. It should stay empty.
create table private.messages_default partition of public.messages default;
select private.create_monthly_partitions('messages');
select cron.schedule('create-message-partitions', '5 3 1 * *', $$select private.create_monthly_partitions('messages')$$);

alter table public.messages enable row level security;

revoke select, insert, update, delete on public.messages from anon, authenticated;
grant select on public.messages to authenticated;
grant insert (id, conversation_id, body) on public.messages to authenticated;

create policy "Members read their conversations' messages"
  on public.messages for select to authenticated
  using (private.is_conversation_member(conversation_id));

create policy "Members send messages as themselves"
  on public.messages for insert to authenticated
  with check (sender_id = (select auth.uid()) and private.is_conversation_member(conversation_id));

-- A message id seen in this chat in the last day is a retry: skip it, and the sender's request still succeeds.
-- (The primary key includes created_at, as partitioned tables require, so it cannot catch retries itself.)
create function private.skip_repeated_message()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform pg_advisory_xact_lock(hashtext('message:' || new.id::text));
  if exists (
    select 1 from public.messages m
    where m.conversation_id = new.conversation_id and m.id = new.id and m.created_at > now() - interval '1 day'
  ) then
    return null;
  end if;
  return new;
end;
$$;

revoke execute on function private.skip_repeated_message () from public;

create trigger messages_skip_repeats before insert on public.messages
  for each row execute function private.skip_repeated_message();

-- 120 a minute is more than anyone types, and stops scripts flooding a chat.
create trigger messages_rate_limit before insert on public.messages
  for each row execute function private.enforce_rate_limit('sender_id', '120', '1 minute');

-- After saving: update the chat list fields and push the message to the chat's private channel.
create function private.deliver_message()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.conversations
  set last_message_at = new.created_at, last_message_preview = left(new.body, 100), last_sender_id = new.sender_id
  where id = new.conversation_id;
  perform realtime.send(
    jsonb_build_object(
      'id', new.id, 'conversation_id', new.conversation_id, 'sender_id', new.sender_id,
      'body', new.body, 'created_at', new.created_at
    ),
    'message',
    'conversation:' || new.conversation_id,
    true
  );
  return null;
end;
$$;

revoke execute on function private.deliver_message () from public;

create trigger messages_deliver after insert on public.messages
  for each row execute function private.deliver_message();

-- Only members may join a chat's channel; nobody may send on it (no insert policy), so every message
-- arrives through the table above, checked and saved.
create policy "Chat members receive their conversation's messages"
  on realtime.messages for select to authenticated
  using (
    realtime.messages.extension = 'broadcast'
    and exists (
      select 1 from public.conversation_members m
      where m.user_id = (select auth.uid()) and 'conversation:' || m.conversation_id = (select realtime.topic())
    )
  );

-------------------------------------------------------------------------------
-- Starting a chat
-------------------------------------------------------------------------------
-- Opens the direct chat with another person, creating it the first time. Returns its id.
-- Both people must have live profiles. Limits for chats with strangers come with Task 4.5.
create function public.start_direct_conversation(other_person uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  pair text;
  conversation uuid;
begin
  if me is null or other_person is null or other_person = me then
    raise exception 'invalid_person';
  end if;
  if (select count(*) from public.profiles where id in (me, other_person) and deleted_at is null) <> 2 then
    raise exception 'person_not_found';
  end if;
  pair := least(me::text, other_person::text) || ':' || greatest(me::text, other_person::text);
  select id into conversation from public.conversations where direct_key = pair;
  if conversation is not null then
    return conversation;
  end if;
  -- Two people starting the same chat at once: the second insert waits for the first, then finds it.
  insert into public.conversations (direct_key, created_by) values (pair, me)
    on conflict (direct_key) do nothing
    returning id into conversation;
  if conversation is null then
    select id into conversation from public.conversations where direct_key = pair;
    return conversation;
  end if;
  insert into public.conversation_members (conversation_id, user_id) values (conversation, me), (conversation, other_person);
  return conversation;
end;
$$;

revoke execute on function public.start_direct_conversation (uuid) from public, anon;
grant execute on function public.start_direct_conversation (uuid) to authenticated;

-- New chats are limited separately from messages, so nobody can open chats with everyone at once.
create trigger conversations_rate_limit before insert on public.conversations
  for each row execute function private.enforce_rate_limit('created_by', '30', '1 hour');
