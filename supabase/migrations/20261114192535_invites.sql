-- Invites (plan Task 6.4): who brought each new person, from the share code their install or link carried.
-- The inviter's team credit after 7 active days arrives with teams (Task 5.2, Rashika's award_points).

create table public.invites (
  -- One inviter per person, for good.
  invitee_id uuid primary key references public.profiles (id) on delete cascade,
  inviter_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  check (invitee_id <> inviter_id)
);

-- The viral dashboard (Task 6.5) and an inviter's own count read invites by inviter, newest first.
create index invites_inviter_idx on public.invites (inviter_id, created_at desc);

alter table public.invites enable row level security;
revoke insert, update, delete on public.invites from anon, authenticated;

create policy "People see who invited them and whom they invited"
  on public.invites for select to authenticated
  using ((select auth.uid()) in (invitee_id, inviter_id));

-- Records that the person with [code] invited the signed-in person. Only once, only in the new person's first week
-- (an invite is how someone joins, not something added later), and never themselves. Returns whether it was saved.
create function public.record_invite(code text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  inviter uuid;
begin
  select id into inviter from public.profiles where share_code = code and deleted_at is null;
  if inviter is null or inviter = me
     or not exists (select 1 from public.profiles where id = me and deleted_at is null and created_at > now() - interval '7 days') then
    return false;
  end if;
  insert into public.invites (invitee_id, inviter_id) values (me, inviter) on conflict do nothing;
  return found;
end;
$$;

revoke execute on function public.record_invite (text) from public, anon;
grant execute on function public.record_invite (text) to authenticated;
