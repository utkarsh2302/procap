"use server";

import { redirect } from "next/navigation";
import type { AuthError } from "@supabase/supabase-js";
import { createStaffClient } from "../../../lib/supabase/server";
import { messages } from "../../../messages/en";

export type SignInState = { phone: string | null; error: string | null };

const m = messages.admin;

/** An Indian mobile number in E.164 form (+91 and 10 digits), or null. Same rule as the app's phone_number.dart. */
function toIndianMobile(typed: string): string | null {
  let digits = typed.replace(/\D/g, "");
  if (digits.length > 10 && digits.startsWith("91")) digits = digits.slice(2);
  if (digits.length > 10 && digits.startsWith("0")) digits = digits.slice(1);
  return /^[6-9]\d{9}$/.test(digits) ? `+91${digits}` : null;
}

function isRateLimited(error: AuthError) {
  return error.status === 429 || error.code === "over_sms_send_rate_limit" || error.code === "over_request_rate_limit";
}

export async function sendCode(_previous: SignInState, form: FormData): Promise<SignInState> {
  const phone = toIndianMobile(String(form.get("phone") ?? ""));
  if (!phone) return { phone: null, error: m.phoneInvalid };
  const supabase = await createStaffClient();
  // Staff sign in to an account they already have; this page never creates one.
  const { error } = await supabase.auth.signInWithOtp({ phone, options: { shouldCreateUser: false } });
  if (error && isRateLimited(error)) return { phone: null, error: m.tooManyTries };
  // A number with no account moves on to the code step like any other, so the page never tells a stranger whether
  // a number is on ProCap. Its code simply never arrives.
  if (error && error.code !== "otp_disabled" && error.code !== "signup_disabled") {
    return { phone: null, error: m.failed };
  }
  return { phone, error: null };
}

export async function verifyCode(previous: SignInState, form: FormData): Promise<SignInState> {
  const phone = toIndianMobile(previous.phone ?? "");
  const code = String(form.get("code") ?? "").replace(/\D/g, "");
  if (!phone) return { phone: null, error: m.phoneInvalid };
  if (code.length !== 6) return { phone, error: m.codeInvalid };
  const supabase = await createStaffClient();
  const { error } = await supabase.auth.verifyOtp({ phone, token: code, type: "sms" });
  if (error) return { phone, error: isRateLimited(error) ? m.tooManyTries : m.codeInvalid };
  redirect("/admin");
}
