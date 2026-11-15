"use client";

import { useState } from "react";
import { Button } from "@astryxdesign/core/Button";
import { HStack } from "@astryxdesign/core/HStack";
import { TextInput } from "@astryxdesign/core/TextInput";
import { messages } from "../../../../messages/en";
import { ActionForm } from "../../../_components/action-form";
import { addStaff } from "../actions";

const m = messages.admin;

/** Adds a person to the staff, found by the code in their profile share link, with one button per role. */
export function AddStaffForm() {
  const [shareCode, setShareCode] = useState("");
  return (
    <ActionForm action={addStaff}>
      <TextInput label={m.shareCodeLabel} htmlName="shareCode" value={shareCode} onChange={setShareCode} />
      <HStack gap={2} wrap="wrap">
        {(Object.keys(m.roles) as (keyof typeof m.roles)[]).map((role) => (
          <Button key={role} type="submit" name="role" value={role} label={`${m.addStaff}: ${m.roles[role]}`} />
        ))}
      </HStack>
    </ActionForm>
  );
}
