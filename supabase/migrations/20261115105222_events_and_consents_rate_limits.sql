-- Security pass (plan Task 11.1): events and consents were the last tables people insert into directly without a
-- rate limit, so a script could flood them. The app sends events in batches of 20 every 30 seconds and saves consents
-- 7 rows at a time; both limits sit far above that.

-- Unchanged apart from the optional fourth argument, the time column to count on: events use occurred_at.
create or replace function private.enforce_rate_limit()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  person uuid := (to_jsonb(new) ->> tg_argv[0])::uuid;
  max_rows integer := tg_argv[1]::integer;
  time_column text := coalesce(tg_argv[3], 'created_at');
  recent integer;
begin
  -- One person's inserts into this table run one at a time, so a burst of parallel requests cannot slip past.
  perform pg_advisory_xact_lock(hashtext(tg_table_name || person::text));
  execute format(
    'select count(*) from (select 1 from %I.%I where %I = $1 and %I > now() - $2::interval limit $3) recent',
    tg_table_schema, tg_table_name, tg_argv[0], time_column
  ) into recent using person, tg_argv[2], max_rows;
  if recent >= max_rows then
    raise exception 'rate_limited' using hint = format('At most %s per %s.', max_rows, tg_argv[2]);
  end if;
  return new;
end;
$$;

-- On the partitioned table the trigger runs on the month's partition, so a window that crosses into a new month counts
-- only the new month's rows: harmless for a limit this loose.
create trigger events_rate_limit before insert on public.events
  for each row execute function private.enforce_rate_limit('user_id', '1000', '10 minutes', 'occurred_at');
create trigger consents_rate_limit before insert on public.consents
  for each row execute function private.enforce_rate_limit('user_id', '100', '1 hour');
