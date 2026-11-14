-- Fixes from the public profile security review.

-- 1. The web page switch becomes a consent record (switch, value, date, notice version), like every other choice
--    about personal data (CLAUDE.md, "Consent"), instead of a bare column.
alter table public.consents
  drop constraint consents_kind_check,
  add constraint consents_kind_check check (kind in (
    'core', 'personalised_feed', 'ad_targeting', 'location', 'chat_analysis', 'recruiter_visibility', 'public_web_profile'
  ));

insert into public.consents (user_id, kind, granted, notice_version)
  select id, 'public_web_profile', true, '2026-11-15' from public.profiles where show_on_web;

create or replace function public.public_profile(code text)
returns table (
  full_name text,
  avatar_path text,
  city text,
  company_name text,
  skills text[],
  verified boolean,
  share_code text
)
language sql
stable
security definer
set search_path = ''
as $$
  select p.full_name, p.avatar_path, p.city, p.company_name, p.skills,
    exists (select 1 from public.verification_requests v where v.user_id = p.id and v.status = 'approved'),
    p.share_code
  from public.profiles p
  where p.share_code = code and p.deleted_at is null and private.has_consent(p.id, 'public_web_profile');
$$;

-- 2. Anyone could list the avatars bucket (every opted-in person's photo and account id) through the storage
--    list endpoints. Visitors now get no rows at all: the web server signs the one photo that public_profile() named.
drop policy "Anyone opens the photo of a profile shown on the web" on storage.objects;
drop function private.is_public_avatar (text);
revoke usage on schema private from anon;
alter table public.profiles drop column show_on_web;

-- 3. avatar_path was free text, so someone could point their profile at another person's photo. A profile's photo
--    must sit in its own folder (where uploads are already forced to go).
alter table public.profiles
  add constraint profiles_avatar_path_own_folder check (avatar_path is null or split_part(avatar_path, '/', 1) = id::text);
