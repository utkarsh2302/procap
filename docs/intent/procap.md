# ProCap: confirmed intent

Confirmed by Utkarsh on 13 Nov 2026. Where this file and `docs/spec/` disagree, this file wins.

## Intent

| | |
|---|---|
| Outcome | ProCap launches on Android and iOS with every feature in the PRD, all polished, plus the full web side: admin panel, company dashboard, public profile and share pages |
| Users | Real estate associates in Jaipur first; developer companies on the web dashboard |
| Timeline | Build starts Mon 16 Nov 2026. Store submission planned around 7 Feb 2027 |
| If behind | The launch date moves. Features and polish are not cut |
| Success | 2,000 daily active users in Jaipur in the first month after launch |
| Constraints | Two full-time partners, neither has used Flutter before, so Claude writes most code. Free tiers and test modes during the build; paid plans switch on at launch |
| Out of scope | Inventory and plot booking (stays in BrickBytes' developer software), cash prizes or paid game entry, metro cities |

## Owners

| Owner | Areas |
|---|---|
| Utkarsh | Foundation (OTP login, onboarding, consent, profile, RERA verification), posts and feed (post, status, like, comment), network (connections, teams, groups, reels, stories), friends map, chat, notifications, sharing loop (share cards, public profiles, invite links, viral dashboard), company dashboard and admin panel (web), security |
| Rashika | Games, courses, quiz, ranks, payment integration, iOS and Play Store release |
| Both | UI/UX |

## Decisions

| Topic | Decision |
|---|---|
| Platforms | Android and iOS together at launch, from one Flutter codebase |
| Web | Next.js on Vercel, with the Astryx design system (theme-neutral) |
| App look | The Flutter theme matches Astryx neutral (colours, spacing and type ported as tokens). Light and dark mode on app and web: follow the phone's setting by default, with a switch |
| Code | Minimal and precise: the smallest complete change, no extra abstraction (ponytail plugin on for the project). Top-notch UI/UX and architecture. Readable by hired developers, who join after funding (about mid-2027) |
| Quality | No bugs tolerated; security top-notch (private data); built to scale to 10 lakh users without a rewrite; fast loading everywhere. The quality bar and speed budgets are in `CLAUDE.md` |
| Learning curve | Users who know only WhatsApp, Instagram and Facebook use every feature without help or searching. Familiar patterns, icon plus word, one main action per screen, few simple words. Real associates test each checkpoint |
| Testing | Each task is fully tested before the next starts: database tests, Flutter unit, widget and integration tests, Playwright and Reticle on the web |
| Working together | The partners are close friends; no approval or confirmation is ever needed between them. Each Claude session sticks to its owner's areas by default, so they don't step on each other's work |
| Repo | One repo: `app/` (Flutter), `web/` (Next.js), `supabase/` (migrations, functions) |
| Backend | Supabase. Free tier during the build, Pro before launch. Mumbai region |
| Web domain | `procap.brickbytes.in` |
| Brand | Astryx neutral and a text logo for now; a real logo later through the theme |
| Apple account | Company account for BrickBytes (needs a D-U-N-S number) |
| Other vendors | Free tiers and test modes during the build (test OTP numbers, Vercel hobby). Bunny Stream pay as you go from week 3. MSG91 and WhatsApp OTP switch on near launch |
| Language | English first. Hindi added in week 11, before launch. Every string is translatable from day 1 |
| AI | The cheapest model that works for each task, picked by testing |
| Recruiting | Companies can find any associate (as in the PRD). Contact is by request only |
| Chat analysis | Ships at launch, only for users who turn on its consent switch |
| Payments | Built for launch, but everything is free for the first 2 to 3 months |
| First users | Developer clients invite their teams; 20 to 30 team leaders signed first; Meta ads; BrickBytes' own consented contact lists |
| Content | AI drafts courses, quiz questions, game levels and scripts; someone at BrickBytes with real estate knowledge reviews them |
| Git | Both partners push straight to main. Migrations are shared (rules in `CLAUDE.md`) |
| Claude sessions | Each partner runs their own Claude session for their own areas. Both follow the repo's `CLAUDE.md` |

## Known risks

1. **Workload is uneven.** Utkarsh's areas are roughly twice Rashika's. The plan is sized honestly, and the launch may move past week 12.
2. **Accounts take time.** Apple Developer, Google Play Console, WhatsApp Business and SMS DLT registration do not exist yet. Open them in week 1; Apple approval for a company can take 1 to 3 weeks.
3. **No lawyer yet.** Chat analysis, location sharing, recruiting reach and DPDP consent wording need legal review before launch.
4. **Errors in the spec docs are not fixed yet.** In `business-plan.md`, a course cut taken on the full price loses about ₹15 per sale, not "about 10%". Also, the Jaipur target (2,000 daily users ≈ 4,000 monthly) sits in a larger column than the revenue table uses.
