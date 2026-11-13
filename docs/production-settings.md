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
