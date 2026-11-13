-- Fixes from the Phase 1 code review.

-- 1. Private profile columns were readable by every signed-in person through the API.
--    Only the public columns can be selected now; the rest stay server-side.
revoke select on public.profiles from authenticated;
grant select (id, full_name, avatar_path, city, company_name, skills, education, experience_years, created_at)
  on public.profiles to authenticated;

-- 2. A NULL inside the skills array slipped past the check (char_length(NULL) is NULL), and broke every
--    screen showing that profile. Refuse NULL items outright.
create or replace function private.skills_are_valid(skills text[])
returns boolean
language sql
immutable
set search_path = ''
as $$
  select coalesce(array_length(skills, 1), 0) <= 10
    and array_position(skills, null) is null
    and not exists (select 1 from unnest(skills) as skill where char_length(skill) not between 1 and 40 or btrim(skill) = '');
$$;

-- 3. One phone, one account was only checked by the app. A profile now needs a registered phone.
--    shortcut: the device id is still chosen by the app; add Play Integrity / App Attest before scale (plan Task 11.1).
create function private.has_registered_device(person uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$ select exists (select 1 from public.devices d where d.user_id = person); $$;

revoke execute on function private.has_registered_device (uuid) from public;
grant execute on function private.has_registered_device (uuid) to authenticated;

drop policy "People create their own profile after agreeing to the core notice" on public.profiles;
create policy "People create their own profile after agreeing to the core notice, from a registered phone"
  on public.profiles for insert to authenticated
  with check (
    id = (select auth.uid())
    and private.has_consent((select auth.uid()), 'core')
    and private.has_registered_device((select auth.uid()))
  );

-- 4. Certificate uploads were unlimited, and a failed request left the file behind.
--    Uploads are allowed only while no request is waiting, and at most 10 files per person.
create function private.certificate_upload_allowed(person uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select not exists (select 1 from public.verification_requests r where r.user_id = person and r.status = 'pending')
    and (select count(*) from storage.objects o
         where o.bucket_id = 'rera-certificates' and (storage.foldername(o.name))[1] = person::text) < 10;
$$;

revoke execute on function private.certificate_upload_allowed (uuid) from public;
grant execute on function private.certificate_upload_allowed (uuid) to authenticated;

drop policy "People upload their own RERA certificate" on storage.objects;
create policy "People upload their own RERA certificate while no request waits, up to 10 files"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'rera-certificates'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and private.certificate_upload_allowed((select auth.uid()))
  );
