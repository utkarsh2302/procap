"use client";

import { useActionState, useState } from "react";
import { Banner } from "@astryxdesign/core/Banner";
import { Button } from "@astryxdesign/core/Button";
import { Text } from "@astryxdesign/core/Text";
import { TextInput } from "@astryxdesign/core/TextInput";
import { VStack } from "@astryxdesign/core/VStack";
import { messages } from "../../messages/en";
import { sendCode, verifyCode, type SignInDestination, type SignInState } from "./actions";

const m = messages.admin;
const start: SignInState = { phone: null, error: null };

/** Phone number, then the code from the SMS: the same two steps as the app. Then opens [destination]. */
export function SignInForm({ destination }: { destination: SignInDestination }) {
  const [sent, sendCodeAction, sending] = useActionState(sendCode, start);
  const [phoneInput, setPhoneInput] = useState("");
  if (!sent.phone) {
    return (
      <form action={sendCodeAction}>
        <VStack gap={4} hAlign="stretch">
          {sent.error ? <Banner status="error" title={sent.error} /> : null}
          <TextInput
            label={m.phoneLabel}
            htmlName="phone"
            type="tel"
            autoComplete="tel-national"
            value={phoneInput}
            onChange={setPhoneInput}
            size="lg"
          />
          <Button type="submit" variant="primary" size="lg" label={m.sendCode} isLoading={sending} />
        </VStack>
      </form>
    );
  }
  return <CodeStep sent={sent} destination={destination} />;
}

function CodeStep({ sent, destination }: { sent: SignInState; destination: SignInDestination }) {
  const [verified, verifyAction, verifying] = useActionState(verifyCode.bind(null, destination), sent);
  const [code, setCode] = useState("");
  return (
    <form action={verifyAction}>
      <VStack gap={4} hAlign="stretch">
        {verified.error ? <Banner status="error" title={verified.error} /> : null}
        <Text color="secondary">
          {m.codeSentTo} {sent.phone}
        </Text>
        <TextInput
          label={m.codeLabel}
          htmlName="code"
          inputMode="numeric"
          autoComplete="one-time-code"
          value={code}
          onChange={setCode}
          size="lg"
        />
        <Button type="submit" variant="primary" size="lg" label={m.signIn} isLoading={verifying} />
      </VStack>
    </form>
  );
}
