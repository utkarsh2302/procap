-- Fixes from the Phase 0 code review.

-- 1. Length limits applied to the trimmed text let a name carry unlimited trailing spaces.
--    Limit the stored value itself, and separately require some non-space text.
alter table public.profiles
  drop constraint profiles_full_name_check,
  add constraint profiles_full_name_check check (char_length(full_name) between 1 and 80 and btrim(full_name) <> ''),
  drop constraint profiles_company_name_check,
  add constraint profiles_company_name_check check (char_length(company_name) between 1 and 120 and btrim(company_name) <> '');

-- 2. Partition bounds were plain dates, read in the session's time zone. Use UTC instants instead,
--    so every run creates the same bounds wherever it runs.
create or replace function private.create_event_partitions(months_ahead integer default 2)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  month_start timestamptz;
begin
  for month_offset in 0..months_ahead loop
    month_start := date_trunc('month', now(), 'UTC') + make_interval(months => month_offset);
    -- shortcut: if rows for this month ever reach the default partition, this create fails and the
    -- cron run shows the error in cron.job_run_details; move those rows out by hand, then rerun.
    execute format(
      'create table if not exists private.%I partition of public.events for values from (%L) to (%L)',
      'events_' || to_char(month_start at time zone 'UTC', 'YYYY_MM'),
      month_start,
      month_start + interval '1 month'
    );
  end loop;
end;
$$;

-- 3. Clarify who may rely on has_consent. It reads anyone's consent, so it stays out of the API
--    (the private schema is never served) and must only be called from policies and server code.
comment on function private.has_consent (uuid, text) is
  'Current consent choice for any person. Only for RLS policies and server functions; never wrap it in a public RPC or view that takes a caller-supplied user id.';
