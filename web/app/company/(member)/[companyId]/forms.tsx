"use client";

import { startTransition, useActionState, useState } from "react";
import { Banner } from "@astryxdesign/core/Banner";
import { Button } from "@astryxdesign/core/Button";
import { FileInput } from "@astryxdesign/core/FileInput";
import { HStack } from "@astryxdesign/core/HStack";
import { TextArea } from "@astryxdesign/core/TextArea";
import { TextInput } from "@astryxdesign/core/TextInput";
import { VStack } from "@astryxdesign/core/VStack";
import { messages } from "../../../../messages/en";
import { ActionForm } from "../../../_components/action-form";
import { addMember, addProject, saveAbout, uploadLogo } from "../actions";

const m = messages.company;

export function AboutForm({ companyId, about }: { companyId: string; about: string }) {
  const [text, setText] = useState(about);
  return (
    <ActionForm action={saveAbout.bind(null, companyId)}>
      <TextArea label={m.aboutLabel} htmlName="about" value={text} onChange={setText} rows={5} maxLength={2000} />
      <Button type="submit" label={m.saveAbout} />
    </ActionForm>
  );
}

/** FileInput holds the chosen file in state rather than in the form, so the upload is sent by hand. */
export function LogoForm({ companyId }: { companyId: string }) {
  const [logo, setLogo] = useState<File | null>(null);
  const [state, upload, uploading] = useActionState(uploadLogo.bind(null, companyId), { error: null });
  function send() {
    if (!logo) return;
    const form = new FormData();
    form.set("logo", logo);
    startTransition(() => upload(form));
  }
  return (
    <VStack gap={2}>
      <FileInput
        label={m.logoLabel}
        accept="image/jpeg,image/png"
        maxSize={512 * 1024}
        value={logo}
        onChange={(files) => setLogo(Array.isArray(files) ? (files[0] ?? null) : files)}
      />
      <Button label={m.uploadLogo} onClick={send} isLoading={uploading} />
      {state.error ? <Banner status="error" title={state.error} /> : null}
    </VStack>
  );
}

export function AddProjectForm({ companyId }: { companyId: string }) {
  const [name, setName] = useState("");
  const [locality, setLocality] = useState("");
  return (
    <ActionForm action={addProject.bind(null, companyId)}>
      <TextInput label={m.projectNameLabel} htmlName="name" value={name} onChange={setName} />
      <TextInput label={m.projectLocalityLabel} htmlName="locality" value={locality} onChange={setLocality} isOptional />
      <Button type="submit" label={m.addProject} />
    </ActionForm>
  );
}

export function AddMemberForm({ companyId }: { companyId: string }) {
  const [shareCode, setShareCode] = useState("");
  return (
    <ActionForm action={addMember.bind(null, companyId)}>
      <TextInput label={m.shareCodeLabel} htmlName="shareCode" value={shareCode} onChange={setShareCode} />
      <HStack gap={2}>
        {(Object.keys(m.roles) as (keyof typeof m.roles)[]).map((role) => (
          <Button key={role} type="submit" name="role" value={role} label={`${m.addMember}: ${m.roles[role]}`} />
        ))}
      </HStack>
    </ActionForm>
  );
}
