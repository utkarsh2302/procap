# Production settings

`supabase/config.toml` configures only the local stack. Set the hosted Supabase project in its dashboard. **Never run `supabase config push`**: it would copy the local test sign-in numbers (fixed code `123456`) to production. Everything below must be set by hand before launch. Keep this list current whenever a local setting is added or changed.

## Auth

| Setting | Production value | Local value | Why |
|---|---|---|---|
| Phone sign-up | On | On | Phone and OTP is the only sign-in (PRD) |
| SMS provider | Send SMS hook → Edge Function calling WhatsApp OTP, with MSG91 SMS as fallback (Task 11.4) | Placeholder Twilio values | Cheapest delivery in India |
| Test OTP numbers | **None** | `919999900001`–`03` with code `123456` | Test numbers bypass SMS; never ship them |
| SMS max frequency | 60 seconds | 60 seconds | Matches the app's "Send again" timer |
| Codes per number | At most 5 in 10 minutes, enforced in the Send SMS hook | Not enforced locally | Supabase has no per-number counter; the hook must keep one |
| Email sign-in | Off | Default | Not used |

## Database and storage

| Setting | Production value | Why |
|---|---|---|
| Region | Mumbai (`ap-south-1`) | DPDP data location (see `docs/spec/architecture.md`) |
| Plan | Pro before launch | Daily backups, no pausing (intent doc) |
| Migrations | Apply `supabase/migrations/` in order with `supabase db push` | Same schema as tested locally |
| `avatars` bucket | Created by migration `onboarding` | Private, 2 MB, JPEG/PNG/WebP |
| `pg_cron` job `create-event-partitions` | Created by migration `shared_tables`; check it ran on the 1st of each month | A failed run lets events pile into the default partition |
| `pg_cron` jobs `purge-deleted-accounts` and `remove-stored-files` | Created by migrations `account_deletion_and_export` and `stored_file_removal` | Accounts deleted over 30 days ago are removed nightly, then their files |
| Vault secrets `project_url` and `service_role_key` | Add both in the dashboard (Project Settings → Vault): the project's API URL and service role key | Without them `remove-stored-files` never runs and removed people's photos stay in storage (DPDP) |
| Edge Function `remove-stored-files` | `supabase functions deploy remove-stored-files` | Deletes queued files through the storage API |
| Database tests on the live project | `supabase test db --linked` after each `db push` | Access rules proven on the real database too |

## Web (Vercel)

| Setting | Production value | Why |
|---|---|---|
| `SUPABASE_URL`, `SUPABASE_ANON_KEY` | The live project's values, as server environment variables | Public profile pages read through `public_profile()` |
| `SUPABASE_SERVICE_ROLE_KEY` | The live project's service role key, server only (never a `NEXT_PUBLIC_` variable) | Signs public profile photos (visitors cannot read photo storage) and counts staff and company sign-in tries (`allow_staff_sign_in`) |
| Domain | `procap.brickbytes.in` | Share links, QR codes and the app's `PUBLIC_WEB_URL` point here |

## Before launch: privacy notice

| Item | Why |
|---|---|
| Name OpenFreeMap (map tiles for the friends map) in the privacy notice's list of processors, or self-host the tiles | Opening the friends map loads tiles around connections' areas from `tiles.openfreemap.org`, which sees the viewer's IP address and the region shown |
| Say that connections can see when a person last opened the app (the friends map shows "seen 2 hours ago") | The area is refreshed on each app open |
