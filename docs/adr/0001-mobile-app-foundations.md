# 1. Mobile app foundations

Date: 14 Nov 2026 · Status: accepted

## Context

The Flutter app is built mostly by AI and reviewed by two partners new to Flutter. Hired developers take it over after funding. The choices below must be standard, well documented and easy to read, and must make the app feel familiar to users who know WhatsApp, Instagram and Facebook.

## Decisions

| Area | Choice | Why |
|---|---|---|
| State | `flutter_riverpod` 3 | The most widely used Flutter state library; testable through provider overrides |
| Navigation | `go_router` with one `StatefulShellRoute` for the five tabs | Official Flutter team package. Each tab keeps its own stack, like Instagram and WhatsApp. Deep links (invite links, Task 6.4) come for free |
| Text and language | Flutter `gen-l10n` with ARB files in `lib/l10n/`; `nullable-getter: false` | Built into Flutter. English is the template; Hindi falls back to English for any missing text |
| Device settings | `shared_preferences`, loaded once in `main()` | Small and standard; loading before start means no flash of the wrong theme |
| Sign-in session | Kept in secure storage (`flutter_secure_storage`: Android Keystore, iOS Keychain) through a custom Supabase `LocalStorage` | The session token grants access to private data; plain preferences can be read from backups and rooted phones |
| Backend settings | Supabase URL and key passed at build time with `--dart-define-from-file` (`env/local.json` committed: local demo values only) | No keys in code; production values come from the build system |
| Folders | `lib/core/` for app-wide pieces, `lib/features/<feature>/` per feature | One obvious home for each thing; each partner works in their own feature folders |
| Look | Astryx neutral colour, spacing and radius tokens ported to `lib/core/theme/app_theme.dart` | App and web look like one product |
| Font | Figtree bundled as one 62 KB variable font | Same font as the web. Bundled, not downloaded at runtime, so it works on weak networks |
| Text size | Body text 16, not Astryx's 14 | Easier to read on small, low-cost phones for users who are not very literate |
| Tab bar | Material `NavigationBar`, labels always shown, outlined icons that fill when selected | Icon plus a word on every tab (PRD UI rule 1); the same filled-when-active pattern users know from Instagram |

## Consequences

- Every screen gets its colours, spacing and text styles from the theme; no hard-coded values.
- The tab set lives in one enum, `AppTab`. The router and the tab bar both read from it, so adding or reordering tabs is a one-place change, and the PRD caps it at five.
- Choosing a different state or navigation library later would touch every feature, so this decision should stand.
