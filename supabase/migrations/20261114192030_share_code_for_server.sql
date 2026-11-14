-- Fix: the share code default ran only for signed-in people, so creating a profile from server code (admin tools,
-- tests, seeds) as service_role failed with "permission denied for function new_share_code".
grant execute on function private.new_share_code () to service_role;
