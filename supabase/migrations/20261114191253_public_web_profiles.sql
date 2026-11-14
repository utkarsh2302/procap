-- Public profile pages on the web (plan Task 6.2): procap.brickbytes.in/u/<share code>, open to anyone with the link.
-- Off until the person turns it on (the PRD does not name public fields, so nothing is public by default); then only
-- name, photo, city, company, skills and the verified tick are shown. Never the phone number or anything private.

alter table public.profiles add column show_on_web boolean not null default false;
grant select (show_on_web), update (show_on_web) on public.profiles to authenticated;

-- The public page's data: the allowed fields of a live profile that is shown on the web, or nothing.
-- Security definer so people who are not signed in can read exactly this and nothing else.
create function public.public_profile(code text)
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
  where p.share_code = code and p.show_on_web and p.deleted_at is null;
$$;

revoke execute on function public.public_profile (text) from public;
grant execute on function public.public_profile (text) to anon, authenticated;

-- The photo of a profile shown on the web can be opened by anyone (through a short-lived signed link); others stay
-- private to signed-in people.
create function private.is_public_avatar(object_name text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.profiles p where p.avatar_path = object_name and p.show_on_web and p.deleted_at is null);
$$;

revoke execute on function private.is_public_avatar (text) from public;
grant execute on function private.is_public_avatar (text) to anon;
grant usage on schema private to anon;

create policy "Anyone opens the photo of a profile shown on the web"
  on storage.objects for select to anon
  using (bucket_id = 'avatars' and private.is_public_avatar(name));

create index profiles_avatar_path_public_idx on public.profiles (avatar_path) where show_on_web;
