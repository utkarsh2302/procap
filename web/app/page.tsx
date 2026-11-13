import { AppShell } from "@astryxdesign/core/AppShell";
import { Heading } from "@astryxdesign/core/Heading";
import { Text } from "@astryxdesign/core/Text";
import { VStack } from "@astryxdesign/core/VStack";
import { messages } from "../messages/en";

export default function HomePage() {
  return (
    <AppShell height="auto" contentPadding={6}>
      <VStack gap={2}>
        <Heading level={1}>{messages.appName}</Heading>
        <Text>{messages.comingSoon}</Text>
      </VStack>
    </AppShell>
  );
}
