"use server";

import { refresh } from "next/cache";
import { redirect } from "next/navigation";
import type { PostgrestError } from "@supabase/supabase-js";
import { createStaffClient } from "../../../lib/supabase/server";
import { shareCodePattern } from "../../../lib/public-profile";
import { messages } from "../../../messages/en";

// Every action checks its input here and leaves the decision on who may do it to the database, which refuses anyone
// without the right staff role.

export type StaffActionState = { error: string | null };

const m = messages.admin;
const uuidPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const done: StaffActionState = { error: null };

function failure(error: PostgrestError): StaffActionState {
  // The list on screen is out of date in each of these cases, so it is refreshed too.
  refresh();
  if (error.code === "42501") return { error: m.notAllowed };
  if (error.message === "nothing_to_resolve" || error.message === "request_not_found") return { error: m.alreadyDecided };
  if (error.message === "invalid_person") return { error: m.cannotRemoveSelf };
  return { error: m.failed };
}

export async function signOut() {
  const supabase = await createStaffClient();
  await supabase.auth.signOut();
  redirect("/admin/login");
}

export async function resolveReports(
  subjectType: string,
  subjectId: string,
  _previous: StaffActionState,
  form: FormData,
): Promise<StaffActionState> {
  const action = form.get("action");
  if (!Object.hasOwn(m.subjectTypes, subjectType) || !uuidPattern.test(subjectId)) return { error: m.failed };
  if (action !== "remove" && action !== "warn" && action !== "dismiss") return { error: m.failed };
  const supabase = await createStaffClient();
  const { error } = await supabase.rpc("resolve_reports", { subject_type: subjectType, subject_id: subjectId, action });
  if (error) return failure(error);
  refresh();
  return done;
}

export async function reviewVerification(
  requestId: number,
  _previous: StaffActionState,
  form: FormData,
): Promise<StaffActionState> {
  const decision = form.get("decision");
  const reason = String(form.get("reason") ?? "").trim();
  if (!Number.isSafeInteger(requestId) || requestId <= 0) return { error: m.failed };
  if (decision !== "approve" && decision !== "reject") return { error: m.failed };
  if (decision === "reject" && (reason === "" || reason.length > 500)) return { error: m.rejectReasonNeeded };
  const supabase = await createStaffClient();
  const { error } = await supabase.rpc("review_verification", {
    request_id: requestId,
    approve: decision === "approve",
    reason: decision === "reject" ? reason : null,
  });
  if (error) return failure(error);
  refresh();
  return done;
}

export async function addStaff(_previous: StaffActionState, form: FormData): Promise<StaffActionState> {
  const shareCode = String(form.get("shareCode") ?? "").trim().toLowerCase();
  const role = String(form.get("role") ?? "");
  if (!Object.hasOwn(m.roles, role)) return { error: m.failed };
  if (!shareCodePattern.test(shareCode)) return { error: m.shareCodeInvalid };
  const supabase = await createStaffClient();
  const person = await personByShareCode(supabase, shareCode);
  if (!person) return { error: m.shareCodeInvalid };
  const { error } = await supabase.rpc("set_staff_role", { person, new_role: role });
  if (error) return failure(error);
  refresh();
  return done;
}

/** The id of the live person with this profile code, or null. */
async function personByShareCode(supabase: Awaited<ReturnType<typeof createStaffClient>>, shareCode: string) {
  const { data, error } = await supabase.from("profiles").select("id").eq("share_code", shareCode).maybeSingle<{ id: string }>();
  if (error) throw error;
  return data?.id ?? null;
}

export async function createCompany(_previous: StaffActionState, form: FormData): Promise<StaffActionState> {
  const name = String(form.get("name") ?? "").trim();
  const city = String(form.get("city") ?? "");
  const shareCode = String(form.get("ownerCode") ?? "").trim().toLowerCase();
  if (name === "" || name.length > 120) return { error: m.companyNameInvalid };
  if (!Object.hasOwn(messages.cities, city) && city !== "other") return { error: m.failed };
  if (!shareCodePattern.test(shareCode)) return { error: m.shareCodeInvalid };
  const supabase = await createStaffClient();
  const owner = await personByShareCode(supabase, shareCode);
  if (!owner) return { error: m.shareCodeInvalid };
  const { error } = await supabase.rpc("create_company", { name, city, owner });
  if (error) return failure(error);
  refresh();
  return done;
}

export async function removeStaff(person: string): Promise<StaffActionState> {
  if (!uuidPattern.test(person)) return { error: m.failed };
  const supabase = await createStaffClient();
  const { error } = await supabase.rpc("set_staff_role", { person, new_role: null });
  if (error) return failure(error);
  refresh();
  return done;
}
