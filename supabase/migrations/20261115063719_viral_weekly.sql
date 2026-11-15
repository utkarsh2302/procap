-- The viral dashboard (plan Task 6.5): shares, people who shared and people who joined through someone's link, per
-- week and city. Counting raw events on every page view would not scale, so a job rolls them up into this small table.
-- Share counts come from events, which are kept only for people who allowed the personalised feed; joins come from
-- invites, which hold everyone.

create table public.viral_weekly (
  -- The Monday the week starts, India time.
  week date not null,
  -- The sharer's or inviter's city.
  city text not null,
  shares integer not null,
  sharers integer not null,
  invited_joins integer not null,
  refreshed_at timestamptz not null default now(),
  primary key (week, city)
);

alter table public.viral_weekly enable row level security;
revoke all on public.viral_weekly from anon, authenticated;
grant select on public.viral_weekly to authenticated;

create policy "Admins read the viral numbers"
  on public.viral_weekly for select to authenticated
  using (private.staff_role() = 'admin');

-- Lets the roll-up read a week of shares without scanning every event.
create index events_shares_idx on public.events (occurred_at) where name = 'share';

-- Recounts every week from [from_week] (a Monday) to now.
create function private.refresh_viral_weekly(from_week date)
returns void
language sql
security definer
set search_path = ''
as $$
  delete from public.viral_weekly where week >= from_week;
  insert into public.viral_weekly (week, city, shares, sharers, invited_joins)
  select week, city, sum(shares), sum(sharers), sum(invited_joins)
  from (
    select date_trunc('week', e.occurred_at at time zone 'Asia/Kolkata')::date as week, p.city,
      count(*) as shares, count(distinct e.user_id) as sharers, 0 as invited_joins
    from public.events e
    join public.profiles p on p.id = e.user_id
    where e.name = 'share' and e.occurred_at >= from_week::timestamp at time zone 'Asia/Kolkata'
    group by 1, 2
    union all
    select date_trunc('week', i.created_at at time zone 'Asia/Kolkata')::date, p.city, 0, 0, count(*)
    from public.invites i
    join public.profiles p on p.id = i.inviter_id
    where i.created_at >= from_week::timestamp at time zone 'Asia/Kolkata'
    group by 1, 2
  ) counts
  group by week, city;
$$;

revoke execute on function private.refresh_viral_weekly (date) from public;

-- This week and last (shares and joins arrive late from phones that were offline), every hour.
select cron.schedule('refresh-viral-weekly', '20 * * * *',
  $$select private.refresh_viral_weekly((date_trunc('week', now() at time zone 'Asia/Kolkata') - interval '7 days')::date)$$);
