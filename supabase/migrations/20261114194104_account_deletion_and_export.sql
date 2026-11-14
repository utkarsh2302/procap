-- Account deletion and data export (plan Task 11.2, DPDP).
-- Deleting hides the person everywhere at once (every rule already hides profiles with deleted_at set); signing back
-- in within 30 days can restore the account; after 30 days a daily job removes it and everything linked to it.

-- Deletes the signed-in person's account: gone from feeds, search, chats and lists at once.
create function public.delete_my_account()
returns void
language sql
security definer
set search_path = ''
as $$
  update public.profiles set deleted_at = now() where id = (select auth.uid()) and deleted_at is null;
$$;

-- When the signed-in person's account was deleted (still restorable for 30 days), or null.
create function public.my_account_deleted_at()
returns timestamptz
language sql
stable
security definer
set search_path = ''
as $$
  select deleted_at from public.profiles where id = (select auth.uid());
$$;

-- Brings back an account deleted less than 30 days ago.
create function public.restore_my_account()
returns void
language sql
security definer
set search_path = ''
as $$
  update public.profiles set deleted_at = null
  where id = (select auth.uid()) and deleted_at > now() - interval '30 days';
$$;

-- Everything the signed-in person has given ProCap, as one JSON document (DPDP: access to one's data).
-- ponytail: built in one request; the larger lists (messages, events) are capped at their newest 10,000 rows. Move to
-- a background job writing a file if people's histories outgrow that.
create function public.export_my_data()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with me as (select (select auth.uid()) as id)
  select jsonb_build_object(
    'exported_at', now(),
    'profile', (select to_jsonb(p) - 'deleted_at' from public.profiles p, me where p.id = me.id),
    'consents', (select coalesce(jsonb_agg(to_jsonb(c) order by c.created_at), '[]') from public.consents c, me where c.user_id = me.id),
    'posts', (select coalesce(jsonb_agg(to_jsonb(p) order by p.created_at), '[]') from public.posts p, me where p.author_id = me.id),
    'comments', (select coalesce(jsonb_agg(to_jsonb(c) order by c.created_at), '[]') from public.post_comments c, me where c.author_id = me.id),
    'likes', (select coalesce(jsonb_agg(to_jsonb(l) order by l.created_at), '[]') from public.post_likes l, me where l.user_id = me.id),
    'connections', (select coalesce(jsonb_agg(jsonb_build_object(
        'with', case when c.requester_id = me.id then c.addressee_id else c.requester_id end,
        'connected_at', c.connected_at) order by c.connected_at), '[]')
      from public.connections c, me where me.id in (c.requester_id, c.addressee_id) and c.status = 'accepted'),
    'follows', (select coalesce(jsonb_agg(to_jsonb(f) order by f.created_at), '[]') from public.follows f, me where f.follower_id = me.id),
    'messages_sent', (select coalesce(jsonb_agg(to_jsonb(m) order by m.created_at), '[]') from (
        select m.* from public.messages m, me where m.sender_id = me.id order by m.created_at desc limit 10000) m),
    'groups', (select coalesce(jsonb_agg(jsonb_build_object('group_id', g.group_id, 'role', g.role, 'joined_at', g.joined_at)), '[]')
      from public.community_group_members g, me where g.user_id = me.id),
    'group_threads', (select coalesce(jsonb_agg(to_jsonb(t) order by t.created_at), '[]') from public.group_threads t, me where t.author_id = me.id),
    'group_replies', (select coalesce(jsonb_agg(to_jsonb(r) order by r.created_at), '[]') from public.group_thread_replies r, me where r.author_id = me.id),
    'reports_made', (select coalesce(jsonb_agg(to_jsonb(r) order by r.created_at), '[]') from public.reports r, me where r.reporter_id = me.id),
    'notifications', (select coalesce(jsonb_agg(to_jsonb(n) order by n.created_at), '[]') from public.notifications n, me where n.user_id = me.id),
    'verification_requests', (select coalesce(jsonb_agg(to_jsonb(v) order by v.created_at), '[]') from public.verification_requests v, me where v.user_id = me.id),
    'invited_by', (select i.inviter_id from public.invites i, me where i.invitee_id = me.id),
    'events', (select coalesce(jsonb_agg(to_jsonb(e) order by e.occurred_at), '[]') from (
        select e.* from public.events e, me where e.user_id = me.id order by e.occurred_at desc limit 10000) e)
  );
$$;

revoke execute on function public.delete_my_account (), public.my_account_deleted_at (), public.restore_my_account (),
  public.export_my_data () from public, anon;
grant execute on function public.delete_my_account (), public.my_account_deleted_at (), public.restore_my_account (),
  public.export_my_data () to authenticated;

-- Removes accounts deleted more than 30 days ago, for good: their sign-in, profile, posts, comments, likes, messages,
-- connections and every other row linked to them (the links cascade from auth.users and profiles).
-- shortcut: stored files (profile photos, post photos, chat photos and voice notes, RERA certificates) are not
-- removed by SQL; a storage-API job must delete each purged person's folders before launch (Task 11.4).
create function private.purge_deleted_accounts()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  purged integer;
begin
  delete from auth.users u
  using public.profiles p
  where p.id = u.id and p.deleted_at < now() - interval '30 days';
  get diagnostics purged = row_count;
  -- A group whose last admin was removed hands admin to its longest-standing member, as when an admin leaves.
  update public.conversation_members m set role = 'admin'
  from (
    select distinct on (cm.conversation_id) cm.conversation_id, cm.user_id
    from public.conversation_members cm
    join public.conversations c on c.id = cm.conversation_id and c.kind = 'group'
    where not exists (select 1 from public.conversation_members a where a.conversation_id = cm.conversation_id and a.role = 'admin')
    order by cm.conversation_id, cm.joined_at, cm.user_id
  ) heir
  where m.conversation_id = heir.conversation_id and m.user_id = heir.user_id;
  update public.community_group_members m set role = 'admin'
  from (
    select distinct on (gm.group_id) gm.group_id, gm.user_id
    from public.community_group_members gm
    where gm.role = 'member'
      and not exists (select 1 from public.community_group_members a where a.group_id = gm.group_id and a.role = 'admin')
    order by gm.group_id, gm.joined_at, gm.user_id
  ) heir
  where m.group_id = heir.group_id and m.user_id = heir.user_id;
  return purged;
end;
$$;

revoke execute on function private.purge_deleted_accounts () from public;

select cron.schedule('purge-deleted-accounts', '30 2 * * *', $$select private.purge_deleted_accounts()$$);

-- A group chat or a group outlives the person who created it: removing their account must not delete it for everyone.
alter table public.conversations
  alter column created_by drop not null,
  drop constraint conversations_created_by_fkey,
  add constraint conversations_created_by_fkey foreign key (created_by) references public.profiles (id) on delete set null;
alter table public.community_groups
  alter column created_by drop not null,
  drop constraint community_groups_created_by_fkey,
  add constraint community_groups_created_by_fkey foreign key (created_by) references public.profiles (id) on delete set null;
