-- Files left behind when a post or a message failed to save after its photo uploaded (the shortcuts noted in the post
-- photos and chat media migrations). Once a day, files uploaded one to eight days ago that nothing points to are
-- queued for the remove-stored-files Edge Function. Only that window is checked: orphans appear right after an upload,
-- so older files were already checked, and the nightly run stays small however much is stored.

-- A post's photo is stored as '<author>/<photo id>' and '<author>/<photo id>-preview'.
create function private.queue_orphan_files()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  queued integer;
begin
  insert into public.storage_cleanup_queue (bucket_id, object_name)
  select o.bucket_id, o.name from storage.objects o
  where o.bucket_id = 'post-photos' and o.created_at between now() - interval '8 days' and now() - interval '1 day'
    and not exists (
      select 1 from public.posts p, jsonb_array_elements(p.photos) photo
      where p.author_id::text = (storage.foldername(o.name))[1]
        and regexp_replace(storage.filename(o.name), '-preview$', '') = photo ->> 'id'
    )
  union all
  select o.bucket_id, o.name from storage.objects o
  where o.bucket_id = 'chat-media' and o.created_at between now() - interval '8 days' and now() - interval '1 day'
    and not exists (select 1 from public.messages m where m.media_path = o.name)
  on conflict do nothing;
  get diagnostics queued = row_count;
  return queued;
end;
$$;

revoke execute on function private.queue_orphan_files () from public;

-- Finding a message by its file, for the check above.
create index messages_media_path_idx on public.messages (media_path) where media_path is not null;

-- Before the nightly removal run (03:30).
select cron.schedule('queue-orphan-files', '0 3 * * *', $$select private.queue_orphan_files()$$);
