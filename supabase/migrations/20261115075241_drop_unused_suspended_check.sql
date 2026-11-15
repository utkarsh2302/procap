-- my_account_suspended_at() was meant to tell a suspended person why they cannot get in, but a suspension also bans
-- sign-in (auth.users.banned_until), so such a person never has a session to call it with. The app explains the ban
-- from the sign-in error instead (user_banned). Removed as unused.
drop function public.my_account_suspended_at();
