import { messages } from "../../../messages/en";
import { SignInPage } from "../../_sign-in/sign-in-page";

export default function CompanySignInPage() {
  return <SignInPage title={messages.company.title} heading={messages.company.signInTitle} destination="/company" />;
}
