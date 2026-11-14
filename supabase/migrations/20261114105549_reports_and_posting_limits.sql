-- Reports and posting limits (plan Task 2.6). Reports feed the moderation queue (Task 8.2).

create table public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  -- Reels, profiles and chat messages are added here as those features arrive.
  subject_type text not null check (subject_type in ('post', 'comment')),
  subject_id uuid not null,
  reason text not null check (reason in ('spam', 'scam', 'abuse', 'adult', 'other')),
  created_at timestamptz not null default now(),
  -- One report per person per item, so "repeated reports" (Task 8.2) counts people, not taps.
  unique (reporter_id, subject_type, subject_id)
);

create index reports_queue_idx on public.reports (created_at, id);
create index reports_subject_idx on public.reports (subject_type, subject_id);

alter table public.reports enable row level security;

-- Reporters cannot read reports back (not even their own): who reported what stays with the BrickBytes team.
revoke select, insert, update, delete on public.reports from anon, authenticated;
grant insert (subject_type, subject_id, reason) on public.reports to authenticated;

create policy "People report posts and comments they can see, as themselves"
  on public.reports for insert to authenticated
  with check (
    reporter_id = (select auth.uid())
    and case subject_type
      when 'post' then exists (select 1 from public.posts p where p.id = subject_id)
      when 'comment' then exists (select 1 from public.post_comments c where c.id = subject_id)
      else false
    end
  );

-- Rate limit for inserts: at most tg_argv[1] rows per person in the last tg_argv[2], counted on the table's
-- created_at, where tg_argv[0] names the person column. Raises 'rate_limited', which the app explains.
-- Security definer so it counts rows the person cannot read back (their reports).
create function private.enforce_rate_limit()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  person uuid := (to_jsonb(new) ->> tg_argv[0])::uuid;
  max_rows integer := tg_argv[1]::integer;
  recent integer;
begin
  -- One person's inserts into this table run one at a time, so a burst of parallel requests cannot slip past.
  perform pg_advisory_xact_lock(hashtext(tg_table_name || person::text));
  execute format(
    'select count(*) from (select 1 from %I.%I where %I = $1 and created_at > now() - $2::interval limit $3) recent',
    tg_table_schema, tg_table_name, tg_argv[0]
  ) into recent using person, tg_argv[2], max_rows;
  if recent >= max_rows then
    raise exception 'rate_limited' using hint = format('At most %s per %s.', max_rows, tg_argv[2]);
  end if;
  return new;
end;
$$;

revoke execute on function private.enforce_rate_limit () from public;

-- Limits sized for a busy associate posting listings, far below what a spam script needs.
create index reports_reporter_idx on public.reports (reporter_id, created_at desc);
drop index public.post_comments_author_idx;
create index post_comments_author_idx on public.post_comments (author_id, created_at desc);

create trigger posts_rate_limit before insert on public.posts
  for each row execute function private.enforce_rate_limit('author_id', '10', '1 hour');
create trigger post_comments_rate_limit before insert on public.post_comments
  for each row execute function private.enforce_rate_limit('author_id', '60', '1 hour');
create trigger reports_rate_limit before insert on public.reports
  for each row execute function private.enforce_rate_limit('reporter_id', '30', '1 hour');
