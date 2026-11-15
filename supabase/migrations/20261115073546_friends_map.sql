-- Friends map (plan Task 10.1): people with the location consent share an approximate area when they open the app;
-- their connections see it on a map, unless hidden from. The area is rounded here, on the server, to about a kilometre
-- (two decimal places), so the exact point is never stored. Turning the consent off takes the person off every map.

create table public.location_areas (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  lat numeric(5, 2) not null check (lat between -90 and 90),
  lng numeric(5, 2) not null check (lng between -180 and 180),
  updated_at timestamptz not null default now()
);

create table public.map_hidden_from (
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  hidden_from uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, hidden_from)
);

-- Read only through the functions below.
alter table public.location_areas enable row level security;
alter table public.map_hidden_from enable row level security;
revoke all on public.location_areas, public.map_hidden_from from anon, authenticated;

-- Saves the signed-in person's area, rounded to about a kilometre. Only with the location consent.
create function public.set_my_area(lat double precision, lng double precision)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  if not private.has_consent(me, 'location') then
    raise exception 'consent_needed';
  end if;
  insert into public.location_areas (user_id, lat, lng) values (me, round(lat::numeric, 2), round(lng::numeric, 2))
    on conflict (user_id) do update set lat = excluded.lat, lng = excluded.lng, updated_at = now();
end;
$$;

create function public.my_area()
returns table (lat numeric, lng numeric, updated_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select a.lat, a.lng, a.updated_at from public.location_areas a where a.user_id = (select auth.uid());
$$;

-- Connections who allow it and have not hidden from the reader, with their area from the last 7 days.
-- ponytail: the 500 most recently seen; show by map region instead if people's networks outgrow that.
create function public.friends_on_map()
returns table (person_id uuid, full_name text, avatar_path text, lat numeric, lng numeric, updated_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select p.id, p.full_name, p.avatar_path, a.lat, a.lng, a.updated_at
  from public.connections c
  join public.profiles p
    on p.id = case when c.requester_id = (select auth.uid()) then c.addressee_id else c.requester_id end
    and p.deleted_at is null and p.suspended_at is null
  join public.location_areas a on a.user_id = p.id and a.updated_at > now() - interval '7 days'
  where (select auth.uid()) in (c.requester_id, c.addressee_id) and c.status = 'accepted'
    and private.has_consent(p.id, 'location')
    and not exists (select 1 from public.map_hidden_from h where h.user_id = p.id and h.hidden_from = (select auth.uid()))
  order by a.updated_at desc
  limit 500;
$$;

-- Hides the signed-in person's area from [person], or shows it again.
create function public.hide_on_map_from(person uuid, hide boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if hide then
    insert into public.map_hidden_from (user_id, hidden_from) values (auth.uid(), person) on conflict do nothing;
  else
    delete from public.map_hidden_from where user_id = auth.uid() and hidden_from = person;
  end if;
end;
$$;

-- The people the signed-in person hides from.
create function public.my_map_hidden_from()
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select h.hidden_from from public.map_hidden_from h where h.user_id = (select auth.uid()) order by h.created_at limit 1000;
$$;

revoke execute on function public.set_my_area (double precision, double precision), public.my_area (), public.friends_on_map (),
  public.hide_on_map_from (uuid, boolean), public.my_map_hidden_from () from public, anon;
grant execute on function public.set_my_area (double precision, double precision), public.my_area (), public.friends_on_map (),
  public.hide_on_map_from (uuid, boolean), public.my_map_hidden_from () to authenticated;

-- Turning the location consent off deletes the area at once.
create function private.forget_area_without_consent()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.kind = 'location' and not new.granted then
    delete from public.location_areas where user_id = new.user_id;
  end if;
  return null;
end;
$$;

revoke execute on function private.forget_area_without_consent () from public;

create trigger consents_forget_area after insert on public.consents
  for each row execute function private.forget_area_without_consent();

-- The data export includes the person's area and whom they hide from. Unchanged apart from those two entries.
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
    'offer_views', (select coalesce(jsonb_agg(to_jsonb(v) order by v.created_at), '[]') from public.offer_views v, me where v.user_id = me.id),
    'offer_opt_ins', (select coalesce(jsonb_agg(to_jsonb(o) order by o.created_at), '[]') from public.offer_opt_ins o, me where o.user_id = me.id),
    'contact_requests', (select coalesce(jsonb_agg(jsonb_build_object('company_id', r.company_id, 'message', r.message,
        'status', r.status, 'created_at', r.created_at, 'decided_at', r.decided_at) order by r.created_at), '[]')
      from public.contact_requests r, me where r.person_id = me.id),
    'portfolio', (select coalesce(jsonb_agg(to_jsonb(i) order by i.created_at), '[]') from public.portfolio_items i, me where i.user_id = me.id),
    'location_area', (select to_jsonb(a) - 'user_id' from public.location_areas a, me where a.user_id = me.id),
    'map_hidden_from', (select coalesce(jsonb_agg(h.hidden_from order by h.created_at), '[]') from public.map_hidden_from h, me where h.user_id = me.id),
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
