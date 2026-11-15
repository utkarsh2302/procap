-- Recruiting search (plan Task 9.2): a company's staff find associates by city and experience. Only people who turned
-- on "Let companies find me" (the recruiter_visibility consent) appear; phone numbers are never part of a profile.
-- Rank and certificate filters join here once Rashika's rank and certificates tables exist.

-- Walks a city's live people in name order, so a page stops as soon as it has 20.
create index profiles_city_name_idx on public.profiles (city, full_name, id) where deleted_at is null and suspended_at is null;

-- ponytail: checks the consent person by person while walking the city in name order; quick while many people allow
-- it. If few do, keep a searchable table of consenting people, updated when consent changes.
create function public.search_associates(
  company uuid,
  search_city text,
  min_experience integer default null,
  after_name text default null,
  after_id uuid default null
)
returns table (
  person_id uuid,
  full_name text,
  avatar_path text,
  city text,
  company_name text,
  experience_years smallint,
  skills text[],
  verified boolean
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if private.company_role(company) is null then
    raise exception 'not_company_staff' using errcode = '42501';
  end if;
  return query
    select p.id, p.full_name, p.avatar_path, p.city, p.company_name, p.experience_years, p.skills, p.verified
    from public.profiles p
    where p.city = search_city
      and p.deleted_at is null and p.suspended_at is null
      and (min_experience is null or p.experience_years >= min_experience)
      and (after_name is null or (p.full_name, p.id) > (after_name, after_id))
      and private.has_consent(p.id, 'recruiter_visibility')
    order by p.full_name, p.id
    limit 20;
end;
$$;

revoke execute on function public.search_associates (uuid, text, integer, text, uuid) from public, anon;
grant execute on function public.search_associates (uuid, text, integer, text, uuid) to authenticated;
