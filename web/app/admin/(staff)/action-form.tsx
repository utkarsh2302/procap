"use client";

import { useActionState, type ReactNode } from "react";
import { Banner } from "@astryxdesign/core/Banner";
import { VStack } from "@astryxdesign/core/VStack";
import type { StaffActionState } from "./actions";

/** A form that runs a staff action and shows what went wrong, if anything, right under it. */
export function ActionForm({
  action,
  children,
}: {
  action: (previous: StaffActionState, form: FormData) => Promise<StaffActionState>;
  children: ReactNode;
}) {
  const [state, formAction] = useActionState(action, { error: null });
  return (
    <form action={formAction}>
      <VStack gap={2}>
        {children}
        {state.error ? <Banner status="error" title={state.error} /> : null}
      </VStack>
    </form>
  );
}
