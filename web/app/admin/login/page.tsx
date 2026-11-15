import { messages } from "../../../messages/en";
import { SignInPage } from "../../_sign-in/sign-in-page";

export default function StaffSignInPage() {
  return <SignInPage title={messages.admin.title} heading={messages.admin.signInTitle} destination="/admin" />;
}
