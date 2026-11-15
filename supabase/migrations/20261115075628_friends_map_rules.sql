-- Friends map rules from the security review (20261115073546).

-- Areas are kept only as long as they are shown (7 days), and never without the location consent (covers a consent
-- turned off at the same moment an area was being saved). Hourly.
create function private.forget_old_areas()
returns void
language sql
security definer
set search_path = ''
as $$
  delete from public.location_areas a
  where a.updated_at < now() - interval '7 days' or not private.has_consent(a.user_id, 'location');
$$;

revoke execute on function private.forget_old_areas () from public;

select cron.schedule('forget-old-areas', '5 * * * *', $$select private.forget_old_areas()$$);

-- Same as before, and the caller must be live too: a suspended or deleted person's last access token (valid up to an
-- hour) shows them nobody.
create or replace function public.friends_on_map()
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
    and exists (select 1 from public.profiles me where me.id = (select auth.uid()) and me.deleted_at is null and me.suspended_at is null)
    and private.has_consent(p.id, 'location')
    and not exists (select 1 from public.map_hidden_from h where h.user_id = p.id and h.hidden_from = (select auth.uid()))
  order by a.updated_at desc
  limit 500;
$$;
