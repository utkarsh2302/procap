-- An item can be decided only while it has open reports. Before this, deciding it twice (two moderators at once, or a
-- double click) gave the author a second strike for one violation. The reports are marked first: a second moderator's
-- update waits on the first one's row locks, then finds nothing open and stops.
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
  update public.reports r set resolved_at = now(), resolution = outcome, resolved_by = me
  where r.subject_type = resolve_reports.subject_type and r.subject_id = resolve_reports.subject_id and r.resolved_at is null;
  get diagnostics resolved = row_count;
  if resolved = 0 then
    raise exception 'nothing_to_resolve';
  end if;
  perform private.set_item_hidden(subject_type, subject_id, case when action = 'remove' then 'removed' end);
  if action <> 'dismiss' then
    insert into public.account_strikes (user_id, subject_type, subject_id, action, moderator_id)
      values (author, subject_type, subject_id, outcome, me);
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
