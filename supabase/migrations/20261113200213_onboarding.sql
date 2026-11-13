-- Onboarding (plan Task 1.2): the 18+ confirmation and profile photos.

-- ProCap is for adults only (PRD). A profile cannot exist without the person confirming they are 18 or older.
-- We record the confirmation, not the birth date: less personal data to hold (DPDP data minimisation).
alter table public.profiles
  add column confirmed_adult boolean not null default false check (confirmed_adult);

grant insert (confirmed_adult) on public.profiles to authenticated;

-- Profile photos: private bucket, small images only (the app resizes to 512 px before upload).
-- Each person writes only inside a folder named with their id.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avatars', 'avatars', false, 2097152, array['image/jpeg', 'image/png', 'image/webp']);

create policy "Signed-in people see profile photos"
  on storage.objects for select to authenticated
  using (bucket_id = 'avatars');

create policy "People upload their own profile photo"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "People replace their own profile photo"
  on storage.objects for update to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text)
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "People remove their own profile photo"
  on storage.objects for delete to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);
