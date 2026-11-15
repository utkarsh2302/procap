import { Suspense } from "react";
import { AppShell } from "@astryxdesign/core/AppShell";
import { Button } from "@astryxdesign/core/Button";
import { Skeleton } from "@astryxdesign/core/Skeleton";
import { Text } from "@astryxdesign/core/Text";
import { TopNav, TopNavItem } from "@astryxdesign/core/TopNav";
import { VStack } from "@astryxdesign/core/VStack";
import { signedInClient } from "../../../lib/supabase/server";
import { messages } from "../../../messages/en";
import { signOut } from "./actions";

export default function CompanyLayout({ children }: LayoutProps<"/company">) {
  return (
    <Suspense fallback={<PageSkeleton />}>
      <CompanyShell>{children}</CompanyShell>
    </Suspense>
  );
}

async function CompanyShell({ children }: { children: React.ReactNode }) {
  await signedInClient("/company/login");
  return (
    <AppShell
      height="auto"
      contentPadding={6}
      topNav={
        <TopNav
          heading={<Text weight="bold">{messages.company.title}</Text>}
          startContent={<TopNavItem label={messages.company.insights} href="/company/insights" />}
          endContent={
            <form action={signOut}>
              <Button type="submit" variant="ghost" label={messages.admin.signOut} />
            </form>
          }
        />
      }
    >
      {children}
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
