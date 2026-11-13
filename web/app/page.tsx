import { AppShell } from "@astryxdesign/core/AppShell";
import { Heading } from "@astryxdesign/core/Heading";
import { Text } from "@astryxdesign/core/Text";
import { VStack } from "@astryxdesign/core/VStack";

export default function HomePage() {
  return (
    <AppShell height="auto" contentPadding={6}>
      <VStack gap={2}>
        <Heading level={1}>ProCap</Heading>
        <Text>Coming soon.</Text>
      </VStack>
    </AppShell>
  );
}
