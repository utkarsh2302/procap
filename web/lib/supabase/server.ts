import "server-only";
import { cookies } from "next/headers";
import { connection } from "next/server";
import { createServerClient } from "@supabase/ssr";

export function supabaseEnv() {
  const url = process.env.SUPABASE_URL;
  const anonKey = process.env.SUPABASE_ANON_KEY;
  if (!url || !anonKey) throw new Error("SUPABASE_URL and SUPABASE_ANON_KEY must be set (see README).");
  return { url, anonKey };
}

/** The service key, for the few server-only steps that act as ProCap itself. It never reaches a browser. */
export function supabaseServiceKey() {
  const serviceKey = process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!serviceKey) throw new Error("SUPABASE_SERVICE_ROLE_KEY must be set on the server (see README).");
  return serviceKey;
}

/** The staff session cookies: unreadable by page scripts and sent only to the staff panel, so a script slipped into
 * any other page of the site could not take a staff session. (Supabase's defaults suit browser clients; this site
 * has none.) */
export const staffCookieOptions = { httpOnly: true, secure: true, sameSite: "lax", path: "/admin" } as const;

/** A Supabase client acting as the signed-in staff member, whose session lives in cookies. It holds no secret key:
 * every query runs with the staff member's own rights, so the database's staff rules decide what they may do.
 * Make a new one for each request. */
export async function createStaffClient() {
  const { url, anonKey } = supabaseEnv();
  // Staff pages are per person and never prerendered; the client also reads the clock, which prerendering refuses.
  await connection();
  const cookieStore = await cookies();
  return createServerClient(url, anonKey, {
    cookieOptions: staffCookieOptions,
    cookies: {
      getAll: () => cookieStore.getAll(),
      setAll(cookiesToSet) {
        try {
          cookiesToSet.forEach(({ name, value, options }) => cookieStore.set(name, value, options));
        } catch {
          // Pages cannot set cookies; only server actions can. proxy.ts refreshes the session before every page.
        }
      },
    },
  });
}
