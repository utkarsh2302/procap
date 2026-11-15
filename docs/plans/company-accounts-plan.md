# Company accounts (plan Task 9.1)

The spec says: companies, company staff and roles; a company page (logo, about, projects, posts) on the web and in
the app; followers. Done when company staff sign in to `/company` and the page appears in the app and can be followed.

## Defaults chosen (the spec leaves these open; Utkarsh to confirm)

1. **Who creates a company:** a ProCap admin, in `/admin/companies`, with the company's name, city and its first
   owner (found by profile code, like adding staff). No self sign-up at launch: a developer is checked by the team
   first, so nobody can pose as a real developer.
2. **Company roles:** `owner` (edits the page and adds or removes company staff) and `editor` (edits the page and
   projects). Later tasks (recruiting, offers, boosts) add rights to these two roles rather than new roles.
3. **Sign-in:** company staff use the same phone OTP sign-in as ProCap staff, at `/company/login`; `/company` shows
   the companies they belong to.
4. **Company page:** name, city, logo, about, and a list of projects (name, locality, short description). Projects
   have no photos at first.
5. **Company posts:** not in this task. A company's posts arrive with Task 9.6 (boost a post), which needs them; until
   then the page shows the company's projects and followers.
6. **Followers:** a separate `company_follows` table (follow and unfollow in the app); the follower count is kept by
   a trigger, never counted live.
7. **Where the app shows companies:** a company page at `/home/companies/:id`, opened from a "Companies in your city"
   list on the Network screen. Explore cities (Task 5.5) later links here too.
8. **`profiles.company_name` stays free text.** Linking a person to a company (and who confirms it) is a separate
   decision for Rashika's company leaderboards.

## Slices

1. Database: `companies`, `company_members`, `company_projects`, `company_follows`, admin `create_company()`, RLS and
   tests.
2. Admin web: create a company and its first owner.
3. Company web: `/company/login`, the company's page editor (about, logo, projects) and its staff.
4. App: company page with Follow, and the city's companies list.

## Out of scope

Company posts and reels (9.6), recruiting (9.2–9.3), offers (9.4), training (9.5), insights (9.7), public web page
for companies (add with the sharing work if wanted).

## Later tasks: defaults chosen (Utkarsh to confirm)

- **Offers and targets (9.4):** associates see a company's running offers on its page with "I'm in"; the company sees
  view and opt-in counts, never who.
- **Recruiting search (9.2):** city and years of experience now; rank and certificate filters join when Rashika's
  tables exist. Only people with "Let companies find me" on appear.
- **Contact requests (9.3):** a request carries the company's offer (up to 1,000 characters) and arrives under
  Chat as "Requests from companies". Accepting opens a chat with the staff member who sent it, starting with the
  offer. A declined request keeps looking unanswered to the company (like a declined connection request), so a decline
  is private. Each company may send 30 requests a calendar month (India time); one open request per person.
- **City insights (9.7):** weekly totals per city; any count under 5 is hidden.
