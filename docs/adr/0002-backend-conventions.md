# 2. Backend conventions

Date: 14 Nov 2026 · Status: accepted

## Context

Both partners write migrations and features against one Supabase database. It will hold private data for up to 10 lakh people, so access rules, consent and scale have to be built in from the first table, not added later.

## Decisions

| Area | Decision | Why |
|---|---|---|
| Access | Row-level security on every table in `public`. A database test fails the build if any table lacks it | Clients talk to the database directly; RLS is the only gate |
| Writable columns | Column-level grants: people can insert or update only the fields they own. System fields (`deleted_at`, `user_id`) are set by defaults or server code | A forgotten policy check cannot let someone mark accounts deleted or write as another person |
| `private` schema | Helper functions, partitions and anything the API must never serve live in `private`, which PostgREST does not expose | Keeps internals (such as reading someone else's consent) out of the public API |
| Consent | `consents` is append-only; the latest row per kind is the current choice. `private.has_consent(user, kind)` is the one way to check it | Full history for DPDP; one function so every feature checks consent the same way |
| Events | `events` is split by month (`partition by range (occurred_at)`), partitions created two months ahead by a `pg_cron` job, plus an always-empty default partition | Cheap to archive old months; inserts never fail at a month boundary |
| Points | Features add points only through Rashika's `award_points()` function, never by writing `point_events` directly | One door keeps the anti-gaming rules in one place |
| Live messages | Chat, typing and Quiz Battle use Realtime Broadcast on private channels, not Postgres Changes | Postgres Changes checks access per subscriber per row and slows down as chat grows |
| Lists | Every list has an index matching its sort order, and is read with a cursor | Pages stay fast at millions of rows |
| Deletion | Account deletion sets `deleted_at`; RLS hides the person at once. The purge after 30 days and signing the person out everywhere are built in Task 11.2 | Honours deletion requests without breaking references immediately |

## Consequences

- Each new table's migration includes its policies, its column grants and a database test for who can and cannot read and write it.
- Calling `has_consent` from the app is not possible by design; features check consent in policies or server functions.
