-- Fix: cancelling a request deleted it even after it was declined, so the sender could cancel and ask again,
-- putting the request back in front of the person who declined. Cancelling now only removes a pending request;
-- a declined one stays (the sender keeps seeing "requested", as before).
create or replace function public.remove_connection(person uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  update public.connections set status = 'declined'
  where requester_id = person and addressee_id = me and status = 'pending';
  if found then
    return;
  end if;
  delete from public.connections
  where status = 'accepted' and ((requester_id = me and addressee_id = person) or (requester_id = person and addressee_id = me))
     or (status = 'pending' and requester_id = me and addressee_id = person);
end;
$$;
