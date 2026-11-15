import { redirect } from "next/navigation";
import { pagesFor, staffSession } from "./staff-access";

/** /admin opens the first page the staff member's role allows. */
export default async function StaffHome() {
  const { role } = await staffSession();
  if (role) redirect(`/admin/${pagesFor[role][0]}`);
  return null;
}
