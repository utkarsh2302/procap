-- Moderators see the photos and voice notes they judge (found in the security review: the queue showed only
-- "[photo]" for a chat photo and the text of a photo post). The queue names each reported item's files; a moderator
-- opens a chat file only while its message has open reports, never the rest of the chat.

-- The files of a reported item, in the order they were shared: a post's full photos, or a message's photo or voice note.
create function private.reported_media(subject_type text, subject_id uuid)
returns text[]
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(array_agg(file order by position), '{}') from (
    select p.author_id || '/' || (photo.value ->> 'id') as file, photo.position
    from public.posts p, jsonb_array_elements(p.photos) with ordinality as photo (value, position)
    where subject_type = 'post' and p.id = subject_id
    union all
    select m.media_path, 1 from public.messages m
    where subject_type = 'message' and m.id = subject_id and m.media_path is not null
  ) files;
$$;

revoke execute on function private.reported_media (text, uuid) from public;

-- Same as before (20261115060313), with the files added as [media].
drop function public.moderation_queue();
create function public.moderation_queue()
returns table (
  subject_type text,
  subject_id uuid,
  report_count bigint,
  reasons text[],
  first_reported_at timestamptz,
  author_id uuid,
  author_name text,
  content text,
  held boolean,
  media text[]
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform private.require_staff(array['moderator', 'admin']);
  return query
    select r.subject_type, r.subject_id, count(*), array_agg(distinct r.reason), min(r.created_at),
      item.author_id, p.full_name, item.content,
      exists (
        select 1 from public.posts x where r.subject_type = 'post' and x.id = r.subject_id and x.hidden_reason = 'held'
        union all
        select 1 from public.post_comments x where r.subject_type = 'comment' and x.id = r.subject_id and x.hidden_reason = 'held'
        union all
        select 1 from public.messages x where r.subject_type = 'message' and x.id = r.subject_id and x.hidden_reason = 'held'
      ),
      private.reported_media(r.subject_type, r.subject_id)
    from public.reports r
    cross join lateral private.reported_item(r.subject_type, r.subject_id) item
    left join public.profiles p on p.id = item.author_id
    where r.resolved_at is null
    group by r.subject_type, r.subject_id, item.author_id, p.full_name, item.content
    order by count(*) desc, min(r.created_at)
    limit 50;
end;
$$;

revoke execute on function public.moderation_queue () from public, anon;
grant execute on function public.moderation_queue () to authenticated;

-- Chat files are named <chat id>/<message id>.<ext>; a moderator opens one only while that message has open reports.
create function private.is_reported_chat_file(object_name text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select private.staff_role() in ('moderator', 'admin')
    and split_part(storage.filename(object_name), '.', 1) ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    and exists (
      select 1 from public.reports r
      join public.messages m on m.id = r.subject_id and m.media_path = object_name
      where r.subject_type = 'message' and r.resolved_at is null
        and r.subject_id = split_part(storage.filename(object_name), '.', 1)::uuid
    );
$$;

revoke execute on function private.is_reported_chat_file (text) from public;
grant execute on function private.is_reported_chat_file (text) to authenticated;

create policy "Moderators open the files of reported messages"
  on storage.objects for select to authenticated
  using (bucket_id = 'chat-media' and private.is_reported_chat_file(name));
