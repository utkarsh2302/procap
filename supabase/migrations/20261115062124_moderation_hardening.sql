-- Hardening from the security review of the staff and moderation change (20261115060313).

-------------------------------------------------------------------------------
-- 1. A message id belongs to one message. The app picks the id (so a resend is recognised), and a reused id in
--    another chat would let the moderation queue show a harmless decoy instead of the reported message, and dismissing
--    it would release the real one. A resend in the same chat within a day is still skipped quietly.
-------------------------------------------------------------------------------
-- ponytail: looks the id up in every month's part of messages (the primary key starts with id); fine for years of
-- months. If that grows slow, keep a small table of message ids.
create or replace function private.skip_repeated_message()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform pg_advisory_xact_lock(hashtext('message:' || new.id::text));
  if exists (
    select 1 from public.messages m
    where m.id = new.id and (m.conversation_id <> new.conversation_id or m.created_at <= now() - interval '1 day')
  ) then
    raise exception 'invalid_message_id';
  end if;
  if exists (
    select 1 from public.messages m
    where m.conversation_id = new.conversation_id and m.id = new.id and m.created_at > now() - interval '1 day'
  ) then
    return null;
  end if;
  return new;
end;
$$;

-------------------------------------------------------------------------------
-- 2. Strikes: one per item, and only admins strike staff, so a moderator cannot suspend the admins who review them.
-------------------------------------------------------------------------------
alter table public.account_strikes add constraint account_strikes_one_per_item unique (user_id, subject_type, subject_id);

-------------------------------------------------------------------------------
-- 3. Removed and held content stays out of reach: hidden messages' files cannot be opened, the chat list stops showing
--    a hidden last message, and removed photos are deleted (post photos are in a public bucket, so hiding the post
--    is not enough).
-------------------------------------------------------------------------------
-- Hides or shows a reported item. 'held' never replaces a decision already made.
create or replace function private.set_item_hidden(subject_type text, subject_id uuid, reason text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  hidden_since timestamptz := case when reason is null then null else now() end;
begin
  case subject_type
    when 'post' then
      update public.posts set hidden_at = hidden_since, hidden_reason = reason
      where id = subject_id and (reason is distinct from 'held' or hidden_at is null);
    when 'comment' then
      update public.post_comments set hidden_at = hidden_since, hidden_reason = reason
      where id = subject_id and (reason is distinct from 'held' or hidden_at is null);
    when 'message' then
      update public.messages set hidden_at = hidden_since, hidden_reason = reason
      where id = subject_id and (reason is distinct from 'held' or hidden_at is null);
      -- The chat list shows the last message's text: blank while it is hidden, back if it is released.
      update public.conversations c
      set last_message_preview = case when reason is null then left(m.body, 100) else '' end
      from public.messages m
      where m.id = subject_id and c.id = m.conversation_id and c.last_message_at = m.created_at;
  end case;
end;
$$;

create or replace function private.hold_after_repeated_reports()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select count(*) from public.reports r
      where r.subject_type = new.subject_type and r.subject_id = new.subject_id and r.resolved_at is null) >= 3 then
    perform private.set_item_hidden(new.subject_type, new.subject_id, 'held');
  end if;
  return null;
end;
$$;

-- Chat members open a chat file only while its message is visible (files are named <chat id>/<message id>.<ext>).
create function private.can_open_chat_file(object_name text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select private.is_member_of_chat_folder(object_name)
    and split_part(storage.filename(object_name), '.', 1) ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    and exists (
      select 1 from public.messages m
      where m.id = split_part(storage.filename(object_name), '.', 1)::uuid
        and m.conversation_id = ((storage.foldername(object_name))[1])::uuid
        and m.hidden_at is null
    );
$$;

revoke execute on function private.can_open_chat_file (text) from public;
grant execute on function private.can_open_chat_file (text) to authenticated;

drop policy "Chat members open their chat's files" on storage.objects;
create policy "Chat members open their chat's files while the message is visible"
  on storage.objects for select to authenticated
  using (bucket_id = 'chat-media' and private.can_open_chat_file(name));

-- Queues a removed item's files for deletion and starts the removal at once.
create function private.remove_item_files(subject_type text, subject_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.storage_cleanup_queue (bucket_id, object_name)
  select 'post-photos', p.author_id || '/' || (photo ->> 'id') || suffix
  from public.posts p, jsonb_array_elements(p.photos) photo, (values (''), ('-preview')) as files (suffix)
  where subject_type = 'post' and p.id = subject_id
  union all
  select 'chat-media', m.media_path from public.messages m
  where subject_type = 'message' and m.id = subject_id and m.media_path is not null
  on conflict do nothing;
  if found then
    perform private.call_remove_stored_files();
  end if;
end;
$$;

revoke execute on function private.remove_item_files (text, uuid) from public;

-- Decides every open report on an item (see 20261115061153 for why the reports are marked first).
create or replace function public.resolve_reports(subject_type text, subject_id uuid, action text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := private.require_staff(array['moderator', 'admin']);
  author uuid;
  outcome text := case action when 'remove' then 'removed' when 'warn' then 'warned' when 'dismiss' then 'dismissed' end;
  resolved integer;
begin
  if outcome is null then
    raise exception 'invalid_action';
  end if;
  select item.author_id into author from private.reported_item(subject_type, subject_id) item;
  if author is null then
    raise exception 'item_not_found';
  end if;
  if private.staff_role() <> 'admin' and exists (select 1 from public.staff_members s where s.user_id = author) then
    raise exception 'admin_needed';
  end if;
  update public.reports r set resolved_at = now(), resolution = outcome, resolved_by = me
  where r.subject_type = resolve_reports.subject_type and r.subject_id = resolve_reports.subject_id and r.resolved_at is null;
  get diagnostics resolved = row_count;
  if resolved = 0 then
    raise exception 'nothing_to_resolve';
  end if;
  perform private.set_item_hidden(subject_type, subject_id, case when action = 'remove' then 'removed' end);
  if action = 'remove' then
    perform private.remove_item_files(subject_type, subject_id);
  end if;
  if action <> 'dismiss' then
    insert into public.account_strikes (user_id, subject_type, subject_id, action, moderator_id)
      values (author, subject_type, subject_id, outcome, me)
      on conflict on constraint account_strikes_one_per_item do nothing;
    perform private.notify(author, case when action = 'remove' then 'content_removed' else 'moderation_warning' end,
      jsonb_build_object('subject_type', subject_type), null, subject_id);
    if (select count(*) from public.account_strikes where user_id = author) >= 3 then
      update public.profiles set suspended_at = now() where id = author and suspended_at is null;
      -- Signed out everywhere, and Supabase Auth refuses new sign-ins and token refreshes for good.
      delete from auth.sessions where user_id = author;
      update auth.users set banned_until = 'infinity' where id = author;
      perform private.audit('account.suspend', 'profiles', author::text, jsonb_build_object('strikes', 3));
    end if;
  end if;
  perform private.audit('report.' || outcome, subject_type, subject_id::text, jsonb_build_object('author', author));
end;
$$;

-------------------------------------------------------------------------------
-- 5. A reporter's data export leaves out which moderator handled their report (the person deciding stays private).
--    Unchanged apart from "- 'resolved_by'" on reports_made.
-------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.export_my_data()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  with me as (select (select auth.uid()) as id)
  select jsonb_build_object(
    'exported_at', now(),
    'profile', (select to_jsonb(p) - 'deleted_at' from public.profiles p, me where p.id = me.id),
    'consents', (select coalesce(jsonb_agg(to_jsonb(c) order by c.created_at), '[]') from public.consents c, me where c.user_id = me.id),
    'posts', (select coalesce(jsonb_agg(to_jsonb(p) order by p.created_at), '[]') from public.posts p, me where p.author_id = me.id),
    'comments', (select coalesce(jsonb_agg(to_jsonb(c) order by c.created_at), '[]') from public.post_comments c, me where c.author_id = me.id),
    'likes', (select coalesce(jsonb_agg(to_jsonb(l) order by l.created_at), '[]') from public.post_likes l, me where l.user_id = me.id),
    'connections', (select coalesce(jsonb_agg(jsonb_build_object(
        'with', case when c.requester_id = me.id then c.addressee_id else c.requester_id end,
        'connected_at', c.connected_at) order by c.connected_at), '[]')
      from public.connections c, me where me.id in (c.requester_id, c.addressee_id) and c.status = 'accepted'),
    'follows', (select coalesce(jsonb_agg(to_jsonb(f) order by f.created_at), '[]') from public.follows f, me where f.follower_id = me.id),
    'messages_sent', (select coalesce(jsonb_agg(to_jsonb(m) order by m.created_at), '[]') from (
        select m.* from public.messages m, me where m.sender_id = me.id order by m.created_at desc limit 10000) m),
    'groups', (select coalesce(jsonb_agg(jsonb_build_object('group_id', g.group_id, 'role', g.role, 'joined_at', g.joined_at)), '[]')
      from public.community_group_members g, me where g.user_id = me.id),
    'group_threads', (select coalesce(jsonb_agg(to_jsonb(t) order by t.created_at), '[]') from public.group_threads t, me where t.author_id = me.id),
    'group_replies', (select coalesce(jsonb_agg(to_jsonb(r) order by r.created_at), '[]') from public.group_thread_replies r, me where r.author_id = me.id),
    'reports_made', (select coalesce(jsonb_agg(to_jsonb(r) - 'resolved_by' order by r.created_at), '[]') from public.reports r, me where r.reporter_id = me.id),
    'notifications', (select coalesce(jsonb_agg(to_jsonb(n) order by n.created_at), '[]') from public.notifications n, me where n.user_id = me.id),
    'verification_requests', (select coalesce(jsonb_agg(to_jsonb(v) order by v.created_at), '[]') from public.verification_requests v, me where v.user_id = me.id),
    'invited_by', (select i.inviter_id from public.invites i, me where i.invitee_id = me.id),
    'events', (select coalesce(jsonb_agg(to_jsonb(e) order by e.occurred_at), '[]') from (
        select e.* from public.events e, me where e.user_id = me.id order by e.occurred_at desc limit 10000) e)
  );
$function$

;
