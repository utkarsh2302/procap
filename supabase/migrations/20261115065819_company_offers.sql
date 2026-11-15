-- Offers and targets (plan Task 9.4): a company posts an incentive scheme or a target with dates; associates see the
-- ones running today on the company's page; each person's view and opt-in counts once; the company sees the counts,
-- never who.

create table public.company_offers (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies (id) on delete cascade,
  kind text not null check (kind in ('incentive', 'target')),
  title text not null check (char_length(btrim(title)) between 1 and 120),
  details text check (char_length(details) <= 2000),
  -- Dates in India time; the offer runs on both days.
  starts_on date not null,
  ends_on date not null,
  view_count integer not null default 0,
  opt_in_count integer not null default 0,
  created_by uuid default auth.uid() references public.profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  check (ends_on >= starts_on)
);

create index company_offers_company_idx on public.company_offers (company_id, starts_on desc, id);

create table public.offer_views (
  offer_id uuid not null references public.company_offers (id) on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (offer_id, user_id)
);

create table public.offer_opt_ins (
  offer_id uuid not null references public.company_offers (id) on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (offer_id, user_id)
);

-- For the rate limits, which count a person's rows by time.
create index offer_views_user_idx on public.offer_views (user_id, created_at desc);
create index offer_opt_ins_user_idx on public.offer_opt_ins (user_id, created_at desc);

-- True while the offer runs (India time).
create function private.offer_is_running(offer uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.company_offers o
    where o.id = offer and (now() at time zone 'Asia/Kolkata')::date between o.starts_on and o.ends_on
  );
$$;

revoke execute on function private.offer_is_running (uuid) from public;
grant execute on function private.offer_is_running (uuid) to authenticated;

alter table public.company_offers enable row level security;
alter table public.offer_views enable row level security;
alter table public.offer_opt_ins enable row level security;
revoke all on public.company_offers, public.offer_views, public.offer_opt_ins from anon, authenticated;
grant select on public.company_offers, public.offer_views, public.offer_opt_ins to authenticated;
grant insert (company_id, kind, title, details, starts_on, ends_on), update (kind, title, details, starts_on, ends_on), delete
  on public.company_offers to authenticated;
grant insert (offer_id) on public.offer_views to authenticated;
grant insert (offer_id), delete on public.offer_opt_ins to authenticated;

create policy "Associates see running offers; company staff see all of theirs" on public.company_offers
  for select to authenticated
  using ((now() at time zone 'Asia/Kolkata')::date between starts_on and ends_on or private.company_role(company_id) is not null);
create policy "Company staff post offers" on public.company_offers for insert to authenticated
  with check (private.company_role(company_id) is not null);
create policy "Company staff edit offers" on public.company_offers for update to authenticated
  using (private.company_role(company_id) is not null) with check (private.company_role(company_id) is not null);
create policy "Company staff remove offers" on public.company_offers for delete to authenticated
  using (private.company_role(company_id) is not null);

create policy "People see their own views" on public.offer_views for select to authenticated
  using (user_id = (select auth.uid()));
create policy "People view running offers as themselves" on public.offer_views for insert to authenticated
  with check (user_id = (select auth.uid()) and private.offer_is_running(offer_id));
create policy "People see their own opt-ins" on public.offer_opt_ins for select to authenticated
  using (user_id = (select auth.uid()));
create policy "People opt in to running offers as themselves" on public.offer_opt_ins for insert to authenticated
  with check (user_id = (select auth.uid()) and private.offer_is_running(offer_id));
create policy "People take back their opt-in" on public.offer_opt_ins for delete to authenticated
  using (user_id = (select auth.uid()));

create trigger offer_views_rate_limit before insert on public.offer_views
  for each row execute function private.enforce_rate_limit('user_id', '500', '1 day');
create trigger offer_opt_ins_rate_limit before insert on public.offer_opt_ins
  for each row execute function private.enforce_rate_limit('user_id', '100', '1 day');

-- Keeps the counts the company sees, so they are never counted live.
create function private.count_offer_responses()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  change integer := case when tg_op = 'INSERT' then 1 else -1 end;
begin
  if tg_table_name = 'offer_views' then
    update public.company_offers set view_count = view_count + change where id = coalesce(new.offer_id, old.offer_id);
  else
    update public.company_offers set opt_in_count = opt_in_count + change where id = coalesce(new.offer_id, old.offer_id);
  end if;
  return null;
end;
$$;

revoke execute on function private.count_offer_responses () from public;

create trigger offer_views_count after insert or delete on public.offer_views
  for each row execute function private.count_offer_responses();
create trigger offer_opt_ins_count after insert or delete on public.offer_opt_ins
  for each row execute function private.count_offer_responses();

-- The data export includes the offers a person viewed and opted in to. Unchanged apart from those two lists.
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
