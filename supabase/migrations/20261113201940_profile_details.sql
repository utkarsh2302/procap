-- Profile details (plan Task 1.4): skills, education and years of experience, edited by the person.

-- Checks on arrays can't use subqueries, so the per-skill length rule lives in a small function.
create function private.skills_are_valid(skills text[])
returns boolean
language sql
immutable
set search_path = ''
as $$
  select coalesce(array_length(skills, 1), 0) <= 10
    and not exists (select 1 from unnest(skills) as skill where char_length(skill) not between 1 and 40 or btrim(skill) = '');
$$;

alter table public.profiles
  add column skills text[] not null default '{}' check (private.skills_are_valid(skills)),
  add column education text check (char_length(education) between 1 and 200 and btrim(education) <> ''),
  add column experience_years smallint check (experience_years between 0 and 60);

grant update (skills, education, experience_years) on public.profiles to authenticated;
