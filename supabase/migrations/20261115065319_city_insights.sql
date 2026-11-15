-- City insights for companies (plan Task 9.7): how many associates each city has, how many joined that week and how
-- many are RERA verified, week by week. Totals only, never individuals: a count under 5 is not shown. A daily job
-- rolls the numbers up, so nothing is counted while a company waits.

create table public.city_insights_weekly (
  -- The Monday the week starts, India time.
  week date not null,
  city text not null,
  -- Live accounts that existed by the end of the week.
  associates integer not null,
  joined integer not null,
  verified integer not null,
  primary key (week, city)
);

-- Read only through city_insights(), which hides small counts.
alter table public.city_insights_weekly enable row level security;
revoke all on public.city_insights_weekly from anon, authenticated;

-- Recounts every week from [from_week] (a Monday) to this week.
-- ponytail: one pass over all live profiles per week counted; fine for the daily job to about a million people. Move to
-- counting only the profiles that changed if it grows slow.
create function private.refresh_city_insights(from_week date)
returns void
language sql
security definer
set search_path = ''
as $$
  delete from public.city_insights_weekly where week >= from_week;
  insert into public.city_insights_weekly (week, city, associates, joined, verified)
  select w.week, p.city,
    count(*) filter (where p.created_at < w.week_end),
    count(*) filter (where p.created_at >= w.week_start and p.created_at < w.week_end),
    count(*) filter (where p.verified and p.created_at < w.week_end)
  from (
    select week::date as week,
      week::timestamp at time zone 'Asia/Kolkata' as week_start,
      (week + interval '7 days')::timestamp at time zone 'Asia/Kolkata' as week_end
    from generate_series(from_week, (date_trunc('week', now() at time zone 'Asia/Kolkata'))::date, interval '7 days') as week
  ) w
  cross join public.profiles p
  where p.deleted_at is null and p.suspended_at is null
  group by w.week, p.city
  having count(*) filter (where p.created_at < w.week_end) > 0;
$$;

revoke execute on function private.refresh_city_insights (date) from public;

select cron.schedule('refresh-city-insights', '40 3 * * *',
  $$select private.refresh_city_insights((date_trunc('week', now() at time zone 'Asia/Kolkata') - interval '7 days')::date)$$);

-- The last 12 weeks for every city, for company staff and ProCap admins. A count under 5 comes back as null, so no
-- single person can be picked out of a small city or a quiet week.
create function public.city_insights()
returns table (week date, city text, associates integer, joined integer, verified integer)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if coalesce(private.staff_role(), '') <> 'admin' and not exists (
    select 1 from public.company_members m
    join public.profiles p on p.id = m.user_id and p.deleted_at is null and p.suspended_at is null
    where m.user_id = (select auth.uid())
  ) then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  return query
    select i.week, i.city,
      case when i.associates >= 5 then i.associates end,
      case when i.joined >= 5 then i.joined end,
      case when i.verified >= 5 then i.verified end
    from public.city_insights_weekly i
    where i.week >= (date_trunc('week', now() at time zone 'Asia/Kolkata') - interval '11 weeks')::date
    order by i.week desc, i.city
    -- 12 weeks of a few dozen cities.
    limit 1000;
end;
$$;

revoke execute on function public.city_insights () from public, anon;
grant execute on function public.city_insights () to authenticated;
