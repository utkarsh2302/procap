# Architecture

ProCap is one Flutter app, one Next.js web app and one Supabase backend. The full design, costs and scaling plan are in `docs/spec/architecture.md`; decisions are recorded in `docs/adr/`. This file describes the code as it is today, and changes whenever the structure does.

## Parts

```
app/        Flutter mobile app (Android and iOS)
web/        Next.js web app: public profiles, share pages, company dashboard, admin panel
supabase/   Database migrations, server functions, database tests
docs/       Intent, spec, plans, decision records
```

```
 Flutter app ──┐
               ├──► Supabase (Postgres, Auth, Realtime, Storage, Edge Functions)
 Next.js web ──┘
```

Both clients talk to Supabase directly. Access is controlled by row-level security in Postgres, and anything that must not be trusted to a client (points, payments, test timing) runs in database functions or Edge Functions.

## app/

| Path | Holds |
|---|---|
| `lib/main.dart` | App entry point: loads device settings, then starts `ProCapApp` (theme, translations, router) |
| `lib/core/app_tab.dart` | The five bottom tabs; the router and the tab bar both read from it |
| `lib/core/router.dart` | All routes. Each tab is a branch with its own navigation stack |
| `lib/core/home_shell.dart` | The frame around every tab: screen plus bottom navigation bar |
| `lib/core/theme/` | Colours, spacing, radii and text styles (ported from Astryx neutral), and the light/dark setting |
| `lib/core/preferences.dart` | Device-local settings |
| `lib/core/paged_list.dart` | `PagedListController`: a list loaded a page at a time with a cursor (used by groups; older lists predate it) |
| `lib/core/file_sharer.dart` | Hands a file (share card, data export) to the phone's share sheet |
| `lib/core/photo_compress.dart` | Re-encodes photos on the phone (smaller, hidden details removed); used by posts and chat |
| `lib/core/event_logger.dart` | Sends view, like, share and skip events to `events` in batches, only while the person allows a personalised feed. Feed posts log views and skips through `PostViewTracker` |
| `lib/l10n/` | Translation files (`app_en.arb`, `app_hi.arb`) and the code Flutter generates from them |
| `lib/features/<feature>/` | One folder per feature, holding its screens, state and data access. So far: `auth` (phone and OTP sign-in), `consent` (first-run screen and Privacy choices), `onboarding` (language, setup steps, profile form), `profile` (Profile tab, edit, someone else's profile at `/home/people/:id`, Appearance), `verification` (RERA verification request), `feed` (Home feed and hashtag pages, writing a post with photos, likes, comments and replies, trending tags), `moderation` (the Report sheet, used by posts and comments and later by reels, profiles and chat), `network` (My network at `/profile/network`: requests, people you may know, my connections; Connect, Follow and Message on someone's profile), `account` (Delete my account at `/profile/delete-account`, restorable by signing in within 30 days at `/restore-account`; Download my data from Profile), `sharing` (share cards: `ShareCard.profile/.certificate/.badge/.gameScore` drawn at 1080 × 1920 and shared with `showShareCard()`; links from `share_link.dart` carry the person's share code; Rashika's features use these), `groups` (Groups at `/profile/groups`: my groups, the city's groups, a group's sub-groups and threads by upvotes, replies, admin removals), `notifications` (bell with unread count on Home, the list at `/home/notifications`, switches per kind at `/profile/notifications`), `companies` (a company's page at `/profile/companies/:id` with Follow, its running offers and targets with I'm in (showing them counts a view), and its projects, opened from Companies in your city on My network; Explore cities at `/profile/explore` lists any city's companies (A to Z) and projects (newest first), 20 at a time; companies are created and edited on the web; companies' contact requests sit at the top of the Chat tab, at `/chats/company-requests`: Accept opens the chat, Delete answers no after a moment for Undo), `chat` (Chat tab list, one-to-one and group chats at `/chats/:id` over the tabs (New group at `/chats/new-group`, members at `/chats/:id/info`), ticks, photos and hold-to-record voice notes, the latest 50 messages of each chat and the list kept on the phone per signed-in person). Shared photo picking is in `lib/core/photo_picker.dart` |
| `test/` | Unit and widget tests |
| `integration_test/` | Full flows, run on a real phone |

App foundations and why they were chosen: `docs/adr/0001-mobile-app-foundations.md`.

## web/

| Path | Holds |
|---|---|
| `app/layout.tsx` | Root layout: wraps every page in the Astryx theme (light and dark follow the device) |
| `app/page.tsx` | Home page |
| `app/u/[code]/page.tsx` | Public profile at `/u/<share code>`: only what the person chose to show on the web (off by default), and Get your own with their invite code. A private profile and an unknown code look the same |
| `lib/public-profile.ts` | Server only: reads `public_profile()` with the public key and signs that profile's photo with the service key (never sent to browsers); cached for at most two minutes |
| `app/_sign-in/` | Sign-in shared by `/admin/login` and `/company/login`: phone number and SMS code through server actions (never creates an account; a number with no account looks the same as any other; tries limited per address and phone by `allow_staff_sign_in()`), then the staff panel or the company dashboard |
| `app/_components/action-form.tsx` | `ActionForm`: a form that runs a server action and shows its error under it |
| `app/company/(member)/` | Company dashboard for a company's own staff: `/company` lists their companies (one opens at once); `/company/<id>` edits the logo, about and projects, posts offers and targets (with their view and opt-in counts), and owners add or remove staff; `/company/<id>/recruit` searches associates who let companies find them (`search_associates()`), by city and experience, 20 at a time, and sends each a contact request with an offer; `/company/<id>/requests` lists sent requests (accepted or no answer: a decline is private) and the month's 30-request count. The database's company rules decide every change; `/company/insights` shows associates per city by week (totals only, under 5 hidden) |
| `app/admin/(staff)/` | Staff panel, by role: Reports (moderators; remove, warn, dismiss), RERA checks (verifiers; certificate through a five-minute signed link, approve or reject with a reason), Staff (admins; add by profile code, remove), Companies (admins; create a company with its first owner), Growth (admins; shares and joins through links by week and city, from `viral_weekly`). Every action calls a database function that checks the role itself; the menu only mirrors it |
| `lib/supabase/server.ts` | `createStaffClient()`: a per-request Supabase client acting as the signed-in person (session in httpOnly cookies, public key only); `signedInClient()` sends anyone not signed in to sign in; `personIdByShareCode()` |
| `proxy.ts` | Refreshes the session before each `/admin` and `/company` page (pages cannot write cookies) |
| `messages/en.ts` | Every user-facing web string |
| `astryx-themes.ts` | Generated by `npx astryx theme add`; do not edit by hand |
| `e2e/` | Playwright tests; `test-people.ts` makes and removes test people through the local admin API |
| `app/reticle-dev.tsx` | Reticle test bridge, development only |

UI is built with the Astryx design system; its rules are in `web/AGENTS.md`.

## supabase/

| Path | Holds |
|---|---|
| `config.toml` | Local stack settings (ports 573xx) |
| `migrations/` | Schema changes, one timestamped file each |
| `tests/database/` | pgTAP tests for tables, access rules and functions |

**First run:** language → phone and OTP → consent → profile → Home. `SetupStatus` in `features/onboarding/setup_status.dart` decides the step; the router keeps people on it. The database enforces the order too (no profile without core consent).

**Tables so far:** `profiles`, `consents` (append-only; `my_consents` view gives the current choices), `events` (split by month, logged only with the personalised-feed consent), `notifications`, `audit_log` (server only). `devices` (one phone, one account; reached only through `register_device()`), `verification_requests` (RERA requests; reviewed by the team), `posts` (text posts and short updates with up to 10 photos as a list on the row; every signed-in person reads them, newest first by a `(created_at, id)` cursor; `like_count` and `comment_count` are kept by triggers), `post_likes` (people read only their own), `post_comments` (replies one level deep, oldest first), `post_hashtags` (written only by a trigger that reads the post text), `trending_hashtags` (top 10 per city by number of people, rebuilt hourly by `pg_cron`), `reports` (one per person per item, with a reason; people can write but never read them; feeds the moderation queue). `conversations` and `conversation_members` (direct chats from `start_direct_conversation()`, one per pair; groups from `create_group()` with the creator's connections, admins add and remove; each member's `delivered_up_to` and `read_up_to` give the ticks, moved only by `mark_chat_seen()` and pushed live as `receipt` broadcasts; members read them; the chat list comes from `my_chats()`), `messages` (split by month like `events`; ids are made on the phone and a repeated id in the same chat within a day is skipped, so retries are safe, while an id reused anywhere else is refused, so a report always means one message; after saving, a trigger updates the chat's last message and pushes the message with `realtime.send` to the private channel `conversation:<id>`, which only members can join and nobody can broadcast on). `connections` (one row per pair: pending, accepted or declined; a declined request still looks pending to its sender, who cannot read the status column; changed only through `request_connection()`, `accept_connection()` and `remove_connection()`; lists from `connection_requests()`, `my_connections()` and `connection_suggestions()`; `private.are_connected()` for server rules), `follows`. The public web page is the `public_web_profile` consent (off unless given): `public_profile(code)` gives anyone the allowed fields of such a profile; visitors cannot read photo storage, so the web server signs that one photo. A profile's photo must sit in its own folder. Every profile has a random `share_code` (8 readable characters) that share links carry. The Home feed is ranked on the server by `ranked_feed()` (connections, follows, same city, popularity, freshness; plain newest first without the personalised-feed consent); posts carry their author's city for it. `notifications` are written only by `private.notify()` (also for Rashika's features): never to yourself, not for kinds turned off in `notification_settings`, repeats within a day collapsed, at most 20 a day; likes, comments, replies and connection requests notify through triggers. Push comes with Task 4.2. `community_groups`, `community_group_members` (removed members stay as `removed`, so they cannot rejoin), `group_threads` (counts kept by triggers; admins hide a thread with `removed_at`), `group_thread_upvotes`, `group_thread_replies`; members read and write, actions through `create_community_group()`, `join_community_group()`, `leave_community_group()`, `remove_community_member()`, `remove_group_thread()`. Account deletion: `delete_my_account()` sets `deleted_at` (every rule hides such profiles at once), `restore_my_account()` undoes it within 30 days, and the daily `private.purge_deleted_accounts()` job removes older ones with all their rows (their stored files are queued in `storage_cleanup_queue` and deleted by the `remove-stored-files` Edge Function in `supabase/functions/`). `export_my_data()` returns a person's rows as JSON. Posting limits: `private.enforce_rate_limit()` triggers allow 10 posts, 60 comments and 30 reports per person per hour, 120 messages a minute, 30 new chats an hour, 50 connection requests and 200 follows a day and raise `rate_limited`, which the app explains. Storage: `chat-media` (private; a folder per chat that only its members can upload to and open through short-lived links; a message's file is named after the message), `avatars` and `rera-certificates` (both private; people write only their own folder; certificates are visible only to their owner), `post-photos` (public links with random ids, cannot be listed; a full photo and a small preview per photo, both made on the phone with EXIF removed). Helper functions and event partitions live in the `private` schema, which the API does not serve. Staff and moderation: `staff_members` (moderator, verifier or admin; changed only by admins through `set_staff_role()`; `private.require_staff()` guards every staff function and `private.audit()` logs every staff action). Three open reports hold an item (`hidden_reason = 'held'`); `moderation_queue()` lists open reports with each item's text and files, and moderators open a reported chat file only while it has open reports; `resolve_reports()` removes, warns or dismisses once per item: remove and warn give one strike per item (only admins strike staff), remove deletes the item's photos, and a third strike sets `profiles.suspended_at`, ends the sessions and bans sign-in. Suspended accounts are hidden everywhere deleted ones are. `verification_queue()` and `review_verification()` give the RERA tick (`profiles.verified`; a verifier cannot review their own request; applicants never see who reviewed them). Companies: `companies` (seen by every signed-in person; name and city set by admins through `create_company()`, about and logo by the company's staff; `follower_count` kept by a trigger), `company_members` (owner or editor; owners change them through `add_company_member()` and `remove_company_member()`, which keep at least one owner), `company_projects`, `company_follows` (people read only their own); logos in the public `company-logos` bucket, uploaded by the company's staff into its folder; `private.company_role()` for the rules. `city_insights_weekly` (rolled up daily; read only through `city_insights()`, which hides counts under 5 and is open to company staff and admins). `viral_weekly` (admins only) rolls up shares from `events` and joins from `invites` per week and city every hour, for the Growth page. `allow_staff_sign_in()` limits staff sign-in tries per address and phone for the web panel. Conventions and why: `docs/adr/0002-backend-conventions.md`.
