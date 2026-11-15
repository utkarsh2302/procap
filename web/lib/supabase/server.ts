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

/** A Supabase client acting as the signed-in staff member, whose session lives in cookies. It holds no secret key:
 * every query runs with the staff member's own rights, so the database's staff rules decide what they may do.
 * Make a new one for each request. */
export async function createStaffClient() {
  const { url, anonKey } = supabaseEnv();
  // Staff pages are per person and never prerendered; the client also reads the clock, which prerendering refuses.
  await connection();
  const cookieStore = await cookies();
  return createServerClient(url, anonKey, {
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
