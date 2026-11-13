-- One phone, one account (plan Task 1.5): a phone stays bound to the first account that signs in on it.
-- Together with OTP sign-in, this stops bulk fake accounts made to farm points.

create table public.devices (
  -- A random id the app creates on first launch and keeps in secure storage.
  device_id text primary key check (device_id ~ '^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'),
  user_id uuid not null references auth.users (id) on delete cascade,
  platform text not null check (platform in ('android', 'ios')),
  created_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now()
);

create index devices_user_idx on public.devices (user_id);

-- Nobody reads or writes devices directly; only register_device below.
alter table public.devices enable row level security;
revoke all on public.devices from anon, authenticated;

-- Binds this phone to the signed-in person, or refreshes last_seen_at if it is already theirs.
-- Raises 'device_in_use' if the phone belongs to another account.
create function public.register_device(device_id text, platform text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller uuid := auth.uid();
  owner uuid;
begin
  if caller is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;

  insert into public.devices as d (device_id, user_id, platform)
  values (register_device.device_id, caller, register_device.platform)
  on conflict on constraint devices_pkey do update set last_seen_at = now()
    where d.user_id = caller
  returning d.user_id into owner;

  -- No row came back: the phone is bound to someone else.
  if owner is null then
    raise exception 'device_in_use' using errcode = 'P0001', hint = 'This phone already has another ProCap account.';
  end if;
end;
$$;

revoke execute on function public.register_device (text, text) from public, anon;
grant execute on function public.register_device (text, text) to authenticated;
