"use client";

import { useActionState, type ReactNode } from "react";
import { Banner } from "@astryxdesign/core/Banner";
import { VStack } from "@astryxdesign/core/VStack";

/** What a form action reports back: what went wrong, or what it did, if it says so. */
export type ActionState = { error: string | null; done?: string };

/** A form that runs an action and shows what went wrong, if anything, right under it. */
export function ActionForm({
  action,
  children,
}: {
  action: (previous: ActionState, form: FormData) => Promise<ActionState>;
  children: ReactNode;
}) {
  const [state, formAction] = useActionState(action, { error: null });
  return (
    <form action={formAction}>
      <VStack gap={2}>
        {children}
        {state.error ? <Banner status="error" title={state.error} /> : null}
        {state.done ? <Banner status="success" title={state.done} /> : null}
      </VStack>
    </form>
  );
}
