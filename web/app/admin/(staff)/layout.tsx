import { Suspense } from "react";
import { AppShell } from "@astryxdesign/core/AppShell";
import { Banner } from "@astryxdesign/core/Banner";
import { Button } from "@astryxdesign/core/Button";
import { Skeleton } from "@astryxdesign/core/Skeleton";
import { Text } from "@astryxdesign/core/Text";
import { TopNav } from "@astryxdesign/core/TopNav";
import { TopNavItem } from "@astryxdesign/core/TopNav";
import { VStack } from "@astryxdesign/core/VStack";
import { messages } from "../../../messages/en";
import { signOut } from "./actions";
import { pagesFor, staffSession } from "./staff-access";

const m = messages.admin;

export default function StaffLayout({ children }: LayoutProps<"/admin">) {
  return (
    <Suspense fallback={<PageSkeleton />}>
      <StaffShell>{children}</StaffShell>
    </Suspense>
  );
}

async function StaffShell({ children }: { children: React.ReactNode }) {
  const { role } = await staffSession();
  const signOutButton = (
    <form action={signOut}>
      <Button type="submit" variant="ghost" label={m.signOut} />
    </form>
  );
  return (
    <AppShell
      height="auto"
      contentPadding={6}
      topNav={
        <TopNav
          heading={<Text weight="bold">{m.title}</Text>}
          startContent={role ? pagesFor[role].map((page) => <TopNavItem key={page} label={m[page]} href={`/admin/${page}`} />) : null}
          endContent={signOutButton}
        />
      }
    >
      {role ? children : <Banner status="warning" title={m.notStaff} />}
    </AppShell>
  );
}

function PageSkeleton() {
  return (
    <VStack gap={4}>
      <Skeleton width="100%" height={48} />
      <Skeleton width="100%" height={240} />
    </VStack>
  );
}
