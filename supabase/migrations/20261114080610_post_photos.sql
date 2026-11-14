-- Photo posts (plan Task 2.2): up to 10 photos per post, made smaller on the phone, in a public bucket.
--
-- Photos live on the post row as a list, so a post and its photos are saved in one insert and a half-saved
-- post cannot exist. Each photo is {"id", "width", "height"}; its files are, in the post-photos bucket,
--   <author id>/<photo id>          the full photo, shown on tap
--   <author id>/<photo id>-preview  a small version for the feed
-- The size (of the preview) lets the feed make room for a photo before it loads.

-- One photo entry, checked step by step (a plain check constraint cannot loop over a list).
create function private.post_photos_are_valid(photos jsonb)
returns boolean
language plpgsql
immutable
set search_path = ''
as $$
declare
  photo jsonb;
begin
  if jsonb_typeof(photos) <> 'array' then
    return false;
  end if;
  if jsonb_array_length(photos) > 10 then
    return false;
  end if;
  for photo in select value from jsonb_array_elements(photos) loop
    if jsonb_typeof(photo) <> 'object' then
      return false;
    end if;
    -- coalesce: an empty object has no keys, and comparing NULL would let it through.
    if coalesce((select array_agg(key order by key) from jsonb_object_keys(photo) as key), '{}') <> array['height', 'id', 'width'] then
      return false;
    end if;
    -- 32 hex characters: the id becomes part of a storage path, so it must not carry slashes or dots.
    if jsonb_typeof(photo -> 'id') <> 'string' or photo ->> 'id' !~ '^[0-9a-f]{32}$' then
      return false;
    end if;
    if jsonb_typeof(photo -> 'width') <> 'number' or jsonb_typeof(photo -> 'height') <> 'number' then
      return false;
    end if;
    if (photo ->> 'width') !~ '^[1-9][0-9]{0,4}$' or (photo ->> 'height') !~ '^[1-9][0-9]{0,4}$' then
      return false;
    end if;
  end loop;
  return true;
end;
$$;

-- Text becomes optional: a post is text, photos, or both.
alter table public.posts
  alter column body drop not null,
  drop constraint posts_body_check,
  add constraint posts_body_check check (body is null or (char_length(body) between 1 and 2000 and btrim(body) <> '')),
  add column photos jsonb not null default '[]' check (private.post_photos_are_valid(photos)),
  add constraint posts_not_empty_check check (body is not null or photos <> '[]'::jsonb);

grant insert (photos) on public.posts to authenticated;

-- Public bucket: post photos are seen by every signed-in person, and public links load faster and can be cached
-- (the same model as the Bunny CDN later). Links hold random ids, so they cannot be guessed.
-- No select policy: nobody can list the bucket through the API, only open a link they were given.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('post-photos', 'post-photos', true, 2097152, array['image/jpeg']);

-- shortcut: files uploaded for a post that then fails to save stay behind; add a cleanup job before launch (Task 11.1).
-- Account deletion (Task 11.2) must also remove the person's post-photos folder: the files stay public until then.
create policy "People upload post photos into their own folder"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'post-photos' and (storage.foldername(name))[1] = (select auth.uid())::text);
