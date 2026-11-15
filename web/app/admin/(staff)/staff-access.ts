import "server-only";
import { redirect } from "next/navigation";
import { createStaffClient } from "../../../lib/supabase/server";

export type StaffRole = "moderator" | "verifier" | "admin";

/** Which pages each role opens. The database enforces the same rule on every action; this only shapes the menu. */
export const pagesFor: Record<StaffRole, readonly ("reports" | "verifications" | "staff" | "growth" | "companies")[]> = {
  moderator: ["reports"],
  verifier: ["verifications"],
  admin: ["reports", "verifications", "staff", "companies", "growth"],
};

/** The signed-in staff member's client and role. Sends anyone not signed in to the sign-in page; role is null for a
 * signed-in person who is not staff. */
export async function staffSession() {
  const supabase = await createStaffClient();
  const { data: claims } = await supabase.auth.getClaims();
  if (!claims) redirect("/admin/login");
  const { data: role, error } = await supabase.rpc("my_staff_role");
  if (error) throw error;
  return { supabase, role: role as StaffRole | null };
}
