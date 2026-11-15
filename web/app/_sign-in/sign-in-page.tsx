import { Card } from "@astryxdesign/core/Card";
import { Center } from "@astryxdesign/core/Center";
import { Heading } from "@astryxdesign/core/Heading";
import { Text } from "@astryxdesign/core/Text";
import { VStack } from "@astryxdesign/core/VStack";
import { messages } from "../../messages/en";
import type { SignInDestination } from "./actions";
import { SignInForm } from "./sign-in-form";

/** The sign-in page of the staff panel and the company dashboard (from the Astryx login template). */
export function SignInPage({ title, heading, destination }: { title: string; heading: string; destination: SignInDestination }) {
  return (
    <Center axis="both" padding={6} minHeight="100dvh">
      {/* The column is capped but shrinks on phones. */}
      <Center axis="horizontal" width="100%" maxWidth={400}>
        <VStack gap={4} hAlign="center" width="100%">
          <Text weight="bold" size="lg">
            {title}
          </Text>
          <Card padding={8} width="100%">
            <VStack gap={4} hAlign="stretch">
              <VStack gap={1} hAlign="center">
                <Heading level={2}>{heading}</Heading>
                <Text color="secondary" size="sm">
                  {messages.admin.signInHint}
                </Text>
              </VStack>
              <SignInForm destination={destination} />
            </VStack>
          </Card>
        </VStack>
      </Center>
    </Center>
  );
}
