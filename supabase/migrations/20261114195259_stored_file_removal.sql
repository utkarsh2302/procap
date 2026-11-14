-- Removing a person's stored files when their account is removed for good (Task 11.2). SQL can delete database rows
-- but not the files behind them, so the purge queues each file here and the remove-stored-files Edge Function
-- deletes them through the storage API, then clears them from the queue.

create table public.storage_cleanup_queue (
  id bigint generated always as identity primary key,
  bucket_id text not null,
  object_name text not null,
  queued_at timestamptz not null default now(),
  unique (bucket_id, object_name)
);

-- Server only: row-level security with no policies, and no rights for the API's roles. The Edge Function uses the
-- service role.
alter table public.storage_cleanup_queue enable row level security;
revoke all on public.storage_cleanup_queue from anon, authenticated;

-- Queues every stored file that belongs to people being removed for good: the folders named after them (profile
-- photos, post photos, RERA certificates) and the chat photos and voice notes they sent.
create function private.queue_files_of(people uuid[])
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.storage_cleanup_queue (bucket_id, object_name)
  select o.bucket_id, o.name from storage.objects o
  where o.bucket_id in ('avatars', 'post-photos', 'rera-certificates')
    and (storage.foldername(o.name))[1] = any (select p::text from unnest(people) p)
  union
  select 'chat-media', m.media_path from public.messages m
  where m.sender_id = any (people) and m.media_path is not null
  on conflict do nothing;
$$;

revoke execute on function private.queue_files_of (uuid[]) from public;

create or replace function private.purge_deleted_accounts()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  leaving uuid[];
  purged integer;
begin
  select coalesce(array_agg(id), '{}') into leaving from public.profiles where deleted_at < now() - interval '30 days';
  if cardinality(leaving) = 0 then
    return 0;
  end if;
  -- Before the rows go: their files are found through them.
  perform private.queue_files_of(leaving);
  -- Afterwards last_sender_id is already empty and the link to the person is lost.
  update public.conversations set last_message_preview = '', last_message_kind = 'text' where last_sender_id = any (leaving);
  delete from auth.users where id = any (leaving);
  get diagnostics purged = row_count;
  -- A group whose last admin was removed hands admin to its longest-standing live member, as when an admin leaves.
  update public.conversation_members m set role = 'admin'
  from (
    select distinct on (cm.conversation_id) cm.conversation_id, cm.user_id
    from public.conversation_members cm
    join public.conversations c on c.id = cm.conversation_id and c.kind = 'group'
    join public.profiles p on p.id = cm.user_id and p.deleted_at is null
    where not exists (select 1 from public.conversation_members a where a.conversation_id = cm.conversation_id and a.role = 'admin')
    order by cm.conversation_id, cm.joined_at, cm.user_id
  ) heir
  where m.conversation_id = heir.conversation_id and m.user_id = heir.user_id;
  update public.community_group_members m set role = 'admin'
  from (
    select distinct on (gm.group_id) gm.group_id, gm.user_id
    from public.community_group_members gm
    join public.profiles p on p.id = gm.user_id and p.deleted_at is null
    where gm.role = 'member'
      and not exists (select 1 from public.community_group_members a where a.group_id = gm.group_id and a.role = 'admin')
    order by gm.group_id, gm.joined_at, gm.user_id
  ) heir
  where m.group_id = heir.group_id and m.user_id = heir.user_id;
  return purged;
end;
$$;

-- Runs the Edge Function an hour after the nightly purge, when the URL and key are in the vault (set per project, see
-- docs/production-settings.md); until then it does nothing.
create extension if not exists pg_net with schema extensions;

create function private.call_remove_stored_files()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  project_url text := (select decrypted_secret from vault.decrypted_secrets where name = 'project_url');
  service_key text := (select decrypted_secret from vault.decrypted_secrets where name = 'service_role_key');
begin
  if project_url is null or service_key is null or not exists (select 1 from public.storage_cleanup_queue) then
    return;
  end if;
  perform net.http_post(
    url := project_url || '/functions/v1/remove-stored-files',
    headers := jsonb_build_object('Authorization', 'Bearer ' || service_key, 'Content-Type', 'application/json'),
    body := '{}'::jsonb
  );
end;
$$;

revoke execute on function private.call_remove_stored_files () from public;

select cron.schedule('remove-stored-files', '30 3 * * *', $$select private.call_remove_stored_files()$$);
