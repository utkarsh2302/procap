-- Plan Task 4.5: 5 free chats with people who are not connections, then blocked (packs and premium come later
-- through payments). And reports on chat messages.

-- Marked when the chat is created, so later connecting or disconnecting does not change what was counted.
alter table public.conversations add column started_with_stranger boolean not null default false;

create or replace function public.start_direct_conversation(other_person uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  pair text;
  conversation uuid;
  stranger boolean;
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
  stranger := not private.are_connected(me, other_person);
  if stranger then
    -- One at a time per person, so parallel requests cannot pass the limit together.
    perform pg_advisory_xact_lock(hashtext('stranger-chats:' || me::text));
    -- 5 free chats with non-connections per person, for good (more come with packs and premium later).
    if (select count(*) from public.conversations where created_by = me and started_with_stranger) >= 5 then
      raise exception 'stranger_chat_limit';
    end if;
  end if;
  -- Two people starting the same chat at once: the second insert waits for the first, then finds it.
  insert into public.conversations (direct_key, created_by, started_with_stranger) values (pair, me, stranger)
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

-- Reports on chat messages: only a member of the chat can report one (row-level security on messages).
alter table public.reports
  drop constraint reports_subject_type_check,
  add constraint reports_subject_type_check check (subject_type in ('post', 'comment', 'message'));

drop policy "People report posts and comments they can see, as themselves" on public.reports;
create policy "People report posts, comments and chat messages they can see, as themselves"
  on public.reports for insert to authenticated
  with check (
    reporter_id = (select auth.uid())
    and case subject_type
      when 'post' then exists (select 1 from public.posts p where p.id = subject_id)
      when 'comment' then exists (select 1 from public.post_comments c where c.id = subject_id)
      when 'message' then exists (select 1 from public.messages m where m.id = subject_id)
      else false
    end
  );
