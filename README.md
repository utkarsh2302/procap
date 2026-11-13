# ProCap

BrickBytes ProCap: one app where real estate associates learn, earn certificates, rank up, play, network and build teams, and where developer companies recruit, train and advertise.

What it does and why: `docs/intent/procap.md` and `docs/spec/`. How the code is organised: `ARCHITECTURE.md`. Conventions for people and AI agents: `CLAUDE.md`.

## What you need

| Tool | Version used | For |
|---|---|---|
| Flutter | 3.47 (Dart 3.13) | `app/` |
| Xcode and CocoaPods | Xcode 26 | iOS builds |
| Android Studio (SDK and licenses) | SDK 36 | Android builds |
| Node.js | 24 | `web/` |
| Supabase CLI | 2.117 or later | `supabase/` |
| Docker Desktop | any recent | local Supabase |

## Run it

**Database** (from the repo root):

```bash
supabase start      # local Postgres, Auth, Storage and Realtime on ports 573xx
supabase test db    # database tests
```

`supabase start` prints the local URLs and keys. They are the same for every developer and work only on your machine.

**Mobile app** (`app/`):

```bash
flutter pub get
flutter run         # on a connected phone
flutter analyze && flutter test
flutter test integration_test   # full flows, on a connected phone
```

**Web** (`web/`):

```bash
npm install
npm run dev         # http://localhost:3000
npm run typecheck && npm run lint
npx playwright install chromium   # once
npm run test:e2e    # Playwright, builds and serves on port 3317
```

## Troubleshooting

- **iOS build fails with "resource fork, Finder information, or similar detritus not allowed".** The repo is inside a folder synced by iCloud (for example Desktop or Documents), and iCloud adds file attributes that block code signing. Move the repo to a folder iCloud doesn't sync, such as `~/Developer/procap`.
- **A port is already in use.** ProCap uses ports 573xx for Supabase and 3317 for Playwright, so it can run next to other local projects. Change them in `supabase/config.toml` or `web/playwright.config.ts` if they clash.
