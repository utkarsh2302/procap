import { Card } from "@astryxdesign/core/Card";
import { Center } from "@astryxdesign/core/Center";
import { Heading } from "@astryxdesign/core/Heading";
import { Text } from "@astryxdesign/core/Text";
import { VStack } from "@astryxdesign/core/VStack";
import { messages } from "../../../messages/en";
import { SignInForm } from "./sign-in-form";

const m = messages.admin;

export default function StaffSignInPage() {
  return (
    <Center axis="both" padding={6} minHeight="100dvh">
      {/* From the Astryx login template: the column is capped but shrinks on phones. */}
      <Center axis="horizontal" width="100%" maxWidth={400}>
      <VStack gap={4} hAlign="center" width="100%">
        <Text weight="bold" size="lg">
          {m.title}
        </Text>
        <Card padding={8} width="100%">
          <VStack gap={4} hAlign="stretch">
            <VStack gap={1} hAlign="center">
              <Heading level={2}>{m.signInTitle}</Heading>
              <Text color="secondary" size="sm">
                {m.signInHint}
              </Text>
            </VStack>
            <SignInForm />
          </VStack>
        </Card>
      </VStack>
      </Center>
    </Center>
  );
}
