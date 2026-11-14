-- Share codes (plan Task 6.1): every profile gets a short random code. Share links (procap.brickbytes.in/u/<code>)
-- carry it: they open the public profile (Task 6.2) and say who invited a new person (Task 6.4).

-- 8 letters and digits without look-alikes (no 0/o, 1/l/i), so a code read out loud or typed from a card works.
-- About 10^12 codes, random, so they cannot be guessed or counted through.
-- Security definer: it runs as the column default while a person creates their profile, and must see every code.
create function private.new_share_code()
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  alphabet constant text := 'abcdefghjkmnpqrstuvwxyz23456789';
  code text;
begin
  loop
    select string_agg(substr(alphabet, 1 + (get_byte(b, 0) % length(alphabet)), 1), '')
      into code
      from (select extensions.gen_random_bytes(1) as b from generate_series(1, 8)) bytes;
    exit when not exists (select 1 from public.profiles where share_code = code);
  end loop;
  return code;
end;
$$;

revoke execute on function private.new_share_code () from public;
grant execute on function private.new_share_code () to authenticated;

alter table public.profiles add column share_code text;
update public.profiles set share_code = private.new_share_code() where share_code is null;
alter table public.profiles
  alter column share_code set default private.new_share_code(),
  alter column share_code set not null,
  add constraint profiles_share_code_unique unique (share_code),
  add constraint profiles_share_code_check check (share_code ~ '^[a-hj-km-np-z2-9]{8}$');

-- Readable by signed-in people (it is printed on shared cards anyway); never chosen by people.
grant select (share_code) on public.profiles to authenticated;
