-- Keeps the demo project moving: every 3 minutes one of the made-up associates posts, likes, comments or sends the
-- demo person (Aarav) a chat message, so the feed, notifications and chats change while someone looks at the demo.
-- Demo project only, after demo_data.sql: psql "$DEMO_DB_URL" -v ON_ERROR_STOP=1 -f supabase/demo/demo_activity.sql
-- Stop it with: select cron.unschedule('demo-activity');

create schema if not exists demo;
revoke all on schema demo from public, anon, authenticated;

create or replace function demo.tick()
returns void
language plpgsql
set search_path = ''
as $$
declare
  aarav constant uuid := 'd0000000-0000-4000-8000-000000000001';
  others uuid[] := array(select id from public.profiles where id::text like 'd0000000-%' and id <> aarav);
  someone uuid := others[1 + floor(random() * array_length(others, 1))::int];
  post_lines text[] := array[
    'Site visit done at Ajmer Road today, 3 clients liked the corner plots. #jaipur #jdaplots',
    'Need a 2 BHK on rent near Malviya Nagar for a bank manager, budget 18k. #rent #requirement',
    'Registry done for my client in Mansarovar 🙏 Smooth work by the sub-registrar office today. #sold',
    'Anyone has a 100 sq yd plot in Kalwar Road under 25 lakh? Buyer ready with cash. #requirement',
    'New project launch on Sirsi Road this Sunday. Associates welcome, lunch included. #newlaunch',
    'Tip: send the location pin and 3 photos before every site visit. Clients come on time. #registrytips',
    'Home loan rates came down a little this week. Good news for first-time buyers. #homeloans',
    'Commercial shop available on Tonk Road, ground floor, 300 sq ft. #rent #tonkroad',
    'Finished my first ProCap course today. The RERA module was very useful. #rera',
    'Villa in Jagatpura, 4 BHK, ready to move. Owner wants a quick deal. #jagatpura',
    'Weekend open house at Vaishali Nagar, bring your clients ☕ #vaishalinagar #openhouse',
    'Looking for a partner associate in Kota for a big plot deal. Commission shared. #kota'];
  comment_lines text[] := array['Great work 👏', 'Please share the location.', 'Sending you a client, check chat.',
    'What is the rate per sq yd?', 'Very useful, thank you!', 'Interested, calling you now.', 'Congratulations! 🎉'];
  chat_lines text[] := array['Are you free for a site visit tomorrow?', 'Client confirmed, sending the token amount today.',
    'Can you share the brochure?', 'Owner reduced the price by 2 lakh.', 'Call me when free 🙏',
    'Registry date is fixed for Friday.', 'Sending photos in a minute.'];
  roll float := random();
  recent_post uuid;
  chat uuid;
begin
  -- Posts this job wrote fade out after 2 days, so its few sentences never fill the feed with repeats. The written
  -- demo posts (ids d1000000-...) stay.
  delete from public.posts where author_id::text like 'd0000000-%' and id::text not like 'd1000000-%'
    and created_at < now() - interval '2 days';

  if roll < 0.1 then
    insert into public.posts (author_id, body) values (someone, post_lines[1 + floor(random() * array_length(post_lines, 1))::int]);
  elsif roll < 0.55 then
    -- Half the likes go to Aarav's own posts, whatever their age, so his notifications keep moving.
    if random() < 0.5 then
      select id into recent_post from public.posts where author_id = aarav and hidden_at is null order by random() limit 1;
    else
      select id into recent_post from public.posts where hidden_at is null and author_id <> someone
        order by created_at desc limit 1 offset floor(random() * 5)::int;
    end if;
    if recent_post is not null then
      insert into public.post_likes (post_id, user_id) values (recent_post, someone) on conflict do nothing;
    end if;
  elsif roll < 0.8 then
    select id into recent_post from public.posts where hidden_at is null and author_id <> someone
      order by created_at desc limit 1 offset floor(random() * 4)::int;
    if recent_post is not null then
      insert into public.post_comments (post_id, author_id, body)
        values (recent_post, someone, comment_lines[1 + floor(random() * array_length(comment_lines, 1))::int]);
    end if;
  else
    -- A message to Aarav from another member of one of his chats.
    select member.conversation_id, member.user_id into chat, someone
      from public.conversation_members member
      join public.conversation_members me on me.conversation_id = member.conversation_id and me.user_id = aarav
      where member.user_id <> aarav
      order by random() limit 1;
    if chat is not null then
      insert into public.messages (conversation_id, sender_id, body)
        values (chat, someone, chat_lines[1 + floor(random() * array_length(chat_lines, 1))::int]);
    end if;
  end if;
exception when raise_exception then
  -- A posting limit said no: skip this tick. Any other error fails the run, so cron.job_run_details shows it.
  if sqlerrm <> 'rate_limited' then
    raise;
  end if;
end;
$$;

revoke all on function demo.tick() from public, anon, authenticated;

select cron.unschedule('demo-activity') where exists (select 1 from cron.job where jobname = 'demo-activity');
select cron.schedule('demo-activity', '*/3 * * * *', $$select demo.tick()$$);
