import "server-only";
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

/** The public profile behind a share code, or null when there is none, the person has not agreed to show it on the
 * web, or the account was deleted (all look the same, so a page never reveals whether a code exists). Cached for at
 * most two minutes, so turning the page off or deleting the account takes effect within two minutes. */
export async function getPublicProfile(code: string): Promise<PublicProfile | null> {
  "use cache";
  cacheLife({ stale: 60, revalidate: 60, expire: 120 });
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

/** A link to the profile photo that works for 5 minutes (a little longer than the page is cached). Visitors cannot
 * read the private photo store at all, so this server signs the one photo public_profile() named, with the service
 * key, which never leaves the server. No photo rather than a broken page. */
async function signedPhotoUrl(path: string): Promise<string | null> {
  const { url } = supabase();
  const serviceKey = process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!serviceKey) throw new Error("SUPABASE_SERVICE_ROLE_KEY must be set on the server (see README).");
  const objectPath = path.split("/").map(encodeURIComponent).join("/");
  const response = await fetch(`${url}/storage/v1/object/sign/avatars/${objectPath}`, {
    method: "POST",
    headers: { apikey: serviceKey, Authorization: `Bearer ${serviceKey}`, "Content-Type": "application/json" },
    body: JSON.stringify({ expiresIn: 300 }),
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
