-- Company hardening (security review of company accounts, 20261115064039).

-- A company's live owners: suspended and deleted accounts cannot manage anything, so they do not count.
create function private.live_company_owners(company uuid)
returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  select count(*) from public.company_members m
  join public.profiles p on p.id = m.user_id and p.deleted_at is null and p.suspended_at is null
  where m.company_id = company and m.role = 'owner';
$$;

revoke execute on function private.live_company_owners (uuid) from public;

-- Owners add staff or change a role; a ProCap admin may too, to give a company whose owners are gone a new one.
-- The company row is locked first, so two owners stepping down at once cannot both pass the owner check.
create or replace function public.add_company_member(company uuid, person uuid, new_role text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if coalesce(private.company_role(company), '') <> 'owner' and coalesce(private.staff_role(), '') <> 'admin' then
    raise exception 'not_company_owner' using errcode = '42501';
  end if;
  perform 1 from public.companies where id = company for update;
  if not exists (select 1 from public.profiles p where p.id = person and p.deleted_at is null and p.suspended_at is null) then
    raise exception 'person_not_found';
  end if;
  insert into public.company_members (company_id, user_id, role, added_by) values (company, person, new_role, auth.uid())
    on conflict (company_id, user_id) do update set role = excluded.role;
  if private.live_company_owners(company) = 0 then
    raise exception 'last_owner';
  end if;
  perform private.audit('company.member', 'company_members', company::text, jsonb_build_object('person', person, 'role', new_role));
end;
$$;

create or replace function public.remove_company_member(company uuid, person uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if coalesce(private.company_role(company), '') <> 'owner' then
    raise exception 'not_company_owner' using errcode = '42501';
  end if;
  perform 1 from public.companies where id = company for update;
  delete from public.company_members m where m.company_id = company and m.user_id = person;
  if private.live_company_owners(company) = 0 then
    raise exception 'last_owner';
  end if;
  perform private.audit('company.member', 'company_members', company::text, jsonb_build_object('person', person, 'role', null));
end;
$$;

-- A logo is a file the dashboard uploaded into the company's own folder, never another company's or another bucket's.
alter table public.companies add constraint companies_logo_in_own_folder
  check (logo_path ~ ('^' || id::text || '/[0-9a-f-]{36}\.(jpg|png)$'));

-- Storage deletes only files the person can also see: without this, replacing a logo left the old file behind.
create policy "Company staff see their logo files" on storage.objects for select to authenticated
  using (bucket_id = 'company-logos' and private.is_company_folder_staff(name));

-- The nightly orphan job also removes logos no company shows (a replaced logo the dashboard could not delete). Logos
-- are checked whatever their age, since one can be replaced long after it was uploaded; the bucket holds about one
-- file per company, so this stays small. Otherwise unchanged from 20261114195522.
create or replace function private.queue_orphan_files()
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
  union all
  select o.bucket_id, o.name from storage.objects o
  where o.bucket_id = 'company-logos' and o.created_at < now() - interval '1 day'
    and not exists (select 1 from public.companies c where c.logo_path = o.name)
  on conflict do nothing;
  get diagnostics queued = row_count;
  return queued;
end;
$$;
