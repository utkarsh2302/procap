import { cacheLife } from "next/cache";

/** What a public profile page shows: only the fields the person agreed to show on the web. */
export type PublicProfile = {
  fullName: string;
  photoUrl: string | null;
  city: string;
  companyName: string | null;
  skills: string[];
  verified: boolean;
  shareCode: string;
};

/** Share codes are 8 readable letters and digits (the database's own check). Anything else is refused before any
 * request, so a made-up link costs nothing. */
const shareCodePattern = /^[a-hj-km-np-z2-9]{8}$/;

function supabase() {
  const url = process.env.SUPABASE_URL;
  const key = process.env.SUPABASE_ANON_KEY;
  if (!url || !key) throw new Error("SUPABASE_URL and SUPABASE_ANON_KEY must be set (see README).");
  return { url, headers: { apikey: key, Authorization: `Bearer ${key}`, "Content-Type": "application/json" } };
}

type PublicProfileRow = {
  full_name: string;
  avatar_path: string | null;
  city: string;
  company_name: string | null;
  skills: string[];
  verified: boolean;
  share_code: string;
};

/** The public profile behind a share code, or null when there is none, it is not shown on the web, or the account was
 * deleted (all look the same, so a page never reveals whether a code exists). Cached for about a minute, so turning
 * the page off takes effect within minutes. */
export async function getPublicProfile(code: string): Promise<PublicProfile | null> {
  "use cache";
  cacheLife("minutes");
  if (!shareCodePattern.test(code)) return null;
  const { url, headers } = supabase();
  const response = await fetch(`${url}/rest/v1/rpc/public_profile`, {
    method: "POST",
    headers,
    body: JSON.stringify({ code }),
    signal: AbortSignal.timeout(5000),
  });
  if (!response.ok) throw new Error(`public_profile failed with ${response.status}`);
  const rows = (await response.json()) as PublicProfileRow[];
  const row = rows[0];
  if (!row) return null;
  return {
    fullName: row.full_name,
    photoUrl: row.avatar_path ? await signedPhotoUrl(row.avatar_path) : null,
    city: row.city,
    companyName: row.company_name,
    skills: row.skills,
    verified: row.verified,
    shareCode: row.share_code,
  };
}

/** A link to the profile photo that works for an hour (longer than the page is cached). The bucket is private; the
 * database lets anyone open the photo only while its profile is shown on the web. No photo rather than a broken page. */
async function signedPhotoUrl(path: string): Promise<string | null> {
  const { url, headers } = supabase();
  const response = await fetch(`${url}/storage/v1/object/sign/avatars/${path}`, {
    method: "POST",
    headers,
    body: JSON.stringify({ expiresIn: 3600 }),
    signal: AbortSignal.timeout(5000),
  });
  if (!response.ok) return null;
  const { signedURL } = (await response.json()) as { signedURL: string };
  return `${url}/storage/v1${signedURL}`;
}

/** The Play Store page for ProCap; the referrer carries the share code, so a new install knows who invited them
 * (read by the app during onboarding, Task 6.4). */
export function installLink(shareCode?: string): string {
  const store = "https://play.google.com/store/apps/details?id=in.brickbytes.procap";
  return shareCode ? `${store}&referrer=${encodeURIComponent(`ref=${shareCode}`)}` : store;
}
