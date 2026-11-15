-- Company accounts (plan Task 9.1; defaults in docs/plans/company-accounts-plan.md). ProCap admins create a company
-- and its first owner; owners manage the company's staff; owners and editors keep the page and projects up to date;
-- every signed-in person sees company pages and can follow them.

create table public.companies (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(btrim(name)) between 1 and 120),
  city text not null check (city ~ '^[a-z][a-z_]{1,39}$'),
  -- In the public company-logos bucket: <company id>/<file>.
  logo_path text check (char_length(logo_path) <= 300),
  about text check (char_length(about) <= 2000),
  follower_count integer not null default 0,
  created_by uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now()
);

create index companies_city_idx on public.companies (city, name, id);

create table public.company_members (
  company_id uuid not null references public.companies (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  role text not null check (role in ('owner', 'editor')),
  added_by uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  primary key (company_id, user_id)
);

create index company_members_user_idx on public.company_members (user_id);

create table public.company_projects (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 1 and 120),
  locality text check (char_length(btrim(locality)) between 1 and 120),
  description text check (char_length(description) <= 1000),
  created_at timestamptz not null default now()
);

create index company_projects_company_idx on public.company_projects (company_id, created_at desc, id);

create table public.company_follows (
  company_id uuid not null references public.companies (id) on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (company_id, user_id)
);

create index company_follows_user_idx on public.company_follows (user_id, created_at desc);

-- The signed-in person's role in [company] ('owner' or 'editor'), or null. Only while their account is live.
create function private.company_role(company uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select m.role from public.company_members m
  join public.profiles p on p.id = m.user_id and p.deleted_at is null and p.suspended_at is null
  where m.company_id = company and m.user_id = (select auth.uid());
$$;

revoke execute on function private.company_role (uuid) from public;
grant execute on function private.company_role (uuid) to authenticated;

alter table public.companies enable row level security;
alter table public.company_members enable row level security;
alter table public.company_projects enable row level security;
alter table public.company_follows enable row level security;

revoke all on public.companies, public.company_members, public.company_projects, public.company_follows from anon, authenticated;
grant select on public.companies, public.company_members, public.company_projects, public.company_follows to authenticated;
-- The name and city are set by ProCap admins; the company keeps its own page up to date.
grant update (about, logo_path) on public.companies to authenticated;
grant insert (company_id, name, locality, description), update (name, locality, description), delete
  on public.company_projects to authenticated;
grant insert (company_id), delete on public.company_follows to authenticated;

create policy "Signed-in people see company pages" on public.companies for select to authenticated using (true);
create policy "Company staff edit their page" on public.companies for update to authenticated
  using (private.company_role(id) is not null) with check (private.company_role(id) is not null);

create policy "Company staff and ProCap admins see who runs a company" on public.company_members
  for select to authenticated using (private.company_role(company_id) is not null or private.staff_role() = 'admin');

create policy "Signed-in people see company projects" on public.company_projects for select to authenticated using (true);
create policy "Company staff add projects" on public.company_projects for insert to authenticated
  with check (private.company_role(company_id) is not null);
create policy "Company staff edit projects" on public.company_projects for update to authenticated
  using (private.company_role(company_id) is not null) with check (private.company_role(company_id) is not null);
create policy "Company staff remove projects" on public.company_projects for delete to authenticated
  using (private.company_role(company_id) is not null);

create policy "People see the companies they follow" on public.company_follows for select to authenticated
  using (user_id = (select auth.uid()));
create policy "People follow companies as themselves" on public.company_follows for insert to authenticated
  with check (user_id = (select auth.uid()));
create policy "People unfollow" on public.company_follows for delete to authenticated
  using (user_id = (select auth.uid()));

create trigger company_follows_rate_limit before insert on public.company_follows
  for each row execute function private.enforce_rate_limit('user_id', '200', '1 day');

-- Keeps companies.follower_count, so the page never counts followers live.
create function private.count_company_followers()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.companies
  set follower_count = follower_count + case when tg_op = 'INSERT' then 1 else -1 end
  where id = coalesce(new.company_id, old.company_id);
  return null;
end;
$$;

revoke execute on function private.count_company_followers () from public;

create trigger company_follows_count after insert or delete on public.company_follows
  for each row execute function private.count_company_followers();

-- ProCap admins create a company with its first owner. Returns the company's id.
create function public.create_company(name text, city text, owner uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := private.require_staff(array['admin']);
  company uuid;
begin
  if not exists (select 1 from public.profiles p where p.id = owner and p.deleted_at is null and p.suspended_at is null) then
    raise exception 'person_not_found';
  end if;
  insert into public.companies (name, city, created_by) values (btrim(name), city, me) returning id into company;
  insert into public.company_members (company_id, user_id, role, added_by) values (company, owner, 'owner', me);
  perform private.audit('company.create', 'companies', company::text, jsonb_build_object('owner', owner, 'name', name));
  return company;
end;
$$;

-- Owners add staff, or change a staff member's role.
create function public.add_company_member(company uuid, person uuid, new_role text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if coalesce(private.company_role(company), '') <> 'owner' then
    raise exception 'not_company_owner' using errcode = '42501';
  end if;
  if not exists (select 1 from public.profiles p where p.id = person and p.deleted_at is null and p.suspended_at is null) then
    raise exception 'person_not_found';
  end if;
  insert into public.company_members (company_id, user_id, role, added_by) values (company, person, new_role, auth.uid())
    on conflict (company_id, user_id) do update set role = excluded.role;
  if not exists (select 1 from public.company_members m where m.company_id = company and m.role = 'owner') then
    raise exception 'last_owner';
  end if;
  perform private.audit('company.member', 'company_members', company::text, jsonb_build_object('person', person, 'role', new_role));
end;
$$;

-- Owners remove staff; a company always keeps at least one owner.
create function public.remove_company_member(company uuid, person uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if coalesce(private.company_role(company), '') <> 'owner' then
    raise exception 'not_company_owner' using errcode = '42501';
  end if;
  delete from public.company_members m where m.company_id = company and m.user_id = person;
  if not exists (select 1 from public.company_members m where m.company_id = company and m.role = 'owner') then
    raise exception 'last_owner';
  end if;
  perform private.audit('company.member', 'company_members', company::text, jsonb_build_object('person', person, 'role', null));
end;
$$;

revoke execute on function public.create_company (text, text, uuid), public.add_company_member (uuid, uuid, text),
  public.remove_company_member (uuid, uuid) from public, anon;
grant execute on function public.create_company (text, text, uuid), public.add_company_member (uuid, uuid, text),
  public.remove_company_member (uuid, uuid) to authenticated;

-- Logos: public links (company pages are seen by everyone), uploaded only by the company's staff into its folder.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('company-logos', 'company-logos', true, 524288, array['image/jpeg', 'image/png']);

create function private.is_company_folder_staff(object_name text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select (storage.foldername(object_name))[1] ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    and private.company_role(((storage.foldername(object_name))[1])::uuid) is not null;
$$;

revoke execute on function private.is_company_folder_staff (text) from public;
grant execute on function private.is_company_folder_staff (text) to authenticated;

create policy "Company staff upload their logo" on storage.objects for insert to authenticated
  with check (bucket_id = 'company-logos' and private.is_company_folder_staff(name));
create policy "Company staff remove their old logos" on storage.objects for delete to authenticated
  using (bucket_id = 'company-logos' and private.is_company_folder_staff(name));

-- The data export includes the companies a person follows. Unchanged apart from 'company_follows'.
CREATE OR REPLACE FUNCTION public.export_my_data()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  with me as (select (select auth.uid()) as id)
  select jsonb_build_object(
    'exported_at', now(),
    'profile', (select to_jsonb(p) - 'deleted_at' from public.profiles p, me where p.id = me.id),
    'consents', (select coalesce(jsonb_agg(to_jsonb(c) order by c.created_at), '[]') from public.consents c, me where c.user_id = me.id),
    'posts', (select coalesce(jsonb_agg(to_jsonb(p) order by p.created_at), '[]') from public.posts p, me where p.author_id = me.id),
    'comments', (select coalesce(jsonb_agg(to_jsonb(c) order by c.created_at), '[]') from public.post_comments c, me where c.author_id = me.id),
    'likes', (select coalesce(jsonb_agg(to_jsonb(l) order by l.created_at), '[]') from public.post_likes l, me where l.user_id = me.id),
    'connections', (select coalesce(jsonb_agg(jsonb_build_object(
        'with', case when c.requester_id = me.id then c.addressee_id else c.requester_id end,
        'connected_at', c.connected_at) order by c.connected_at), '[]')
      from public.connections c, me where me.id in (c.requester_id, c.addressee_id) and c.status = 'accepted'),
    'follows', (select coalesce(jsonb_agg(to_jsonb(f) order by f.created_at), '[]') from public.follows f, me where f.follower_id = me.id),
    'company_follows', (select coalesce(jsonb_agg(to_jsonb(f) order by f.created_at), '[]') from public.company_follows f, me where f.user_id = me.id),
    'messages_sent', (select coalesce(jsonb_agg(to_jsonb(m) order by m.created_at), '[]') from (
        select m.* from public.messages m, me where m.sender_id = me.id order by m.created_at desc limit 10000) m),
    'groups', (select coalesce(jsonb_agg(jsonb_build_object('group_id', g.group_id, 'role', g.role, 'joined_at', g.joined_at)), '[]')
      from public.community_group_members g, me where g.user_id = me.id),
    'group_threads', (select coalesce(jsonb_agg(to_jsonb(t) order by t.created_at), '[]') from public.group_threads t, me where t.author_id = me.id),
    'group_replies', (select coalesce(jsonb_agg(to_jsonb(r) order by r.created_at), '[]') from public.group_thread_replies r, me where r.author_id = me.id),
    'reports_made', (select coalesce(jsonb_agg(to_jsonb(r) - 'resolved_by' order by r.created_at), '[]') from public.reports r, me where r.reporter_id = me.id),
    'notifications', (select coalesce(jsonb_agg(to_jsonb(n) order by n.created_at), '[]') from public.notifications n, me where n.user_id = me.id),
    'verification_requests', (select coalesce(jsonb_agg(to_jsonb(v) - 'reviewed_by' order by v.created_at), '[]') from public.verification_requests v, me where v.user_id = me.id),
    'invited_by', (select i.inviter_id from public.invites i, me where i.invitee_id = me.id),
    'events', (select coalesce(jsonb_agg(to_jsonb(e) order by e.occurred_at), '[]') from (
        select e.* from public.events e, me where e.user_id = me.id order by e.occurred_at desc limit 10000) e)
  );
$function$

;
