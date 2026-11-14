import { Suspense } from "react";
import { AppShell } from "@astryxdesign/core/AppShell";
import { Avatar } from "@astryxdesign/core/Avatar";
import { Button } from "@astryxdesign/core/Button";
import { Heading } from "@astryxdesign/core/Heading";
import { HStack } from "@astryxdesign/core/HStack";
import { Skeleton } from "@astryxdesign/core/Skeleton";
import { Text } from "@astryxdesign/core/Text";
import { Token } from "@astryxdesign/core/Token";
import { VStack } from "@astryxdesign/core/VStack";
import { messages } from "../../../messages/en";
import { getPublicProfile, installLink } from "../../../lib/public-profile";

/** A person's public profile, opened from their share card or link: what they chose to show on the web, and a big
 * "Get your own" button that installs ProCap with their invite code. */
export default function PublicProfilePage({ params }: PageProps<"/u/[code]">) {
  return (
    <AppShell height="auto" contentPadding={6}>
      <Suspense fallback={<ProfileSkeleton />}>
        {params.then(({ code }) => (
          <Profile code={code} />
        ))}
      </Suspense>
    </AppShell>
  );
}

async function Profile({ code }: { code: string }) {
  const profile = await getPublicProfile(code);
  if (!profile) {
    return (
      <VStack gap={4} hAlign="center">
        <Heading level={1}>{messages.profileNotPublic}</Heading>
        <Text>{messages.appDescription}</Text>
        <Button variant="primary" size="lg" href={installLink()} label={messages.getYourOwn} />
      </VStack>
    );
  }
  // "Another city" means nothing to a visitor, so only named cities are shown.
  const city = profile.city in messages.cities ? messages.cities[profile.city as keyof typeof messages.cities] : null;
  const place = [city, profile.companyName].filter(Boolean).join(" · ");
  return (
    <VStack gap={4} hAlign="center">
      <Avatar src={profile.photoUrl ?? undefined} name={profile.fullName} size={128} tooltip={false} />
      <VStack gap={1} hAlign="center">
        <Heading level={1}>{profile.fullName}</Heading>
        {profile.verified ? <Token label={messages.verified} color="green" /> : null}
        {place ? <Text>{place}</Text> : null}
      </VStack>
      {profile.skills.length > 0 ? (
        <HStack gap={2} wrap="wrap" hAlign="center">
          {profile.skills.map((skill) => (
            <Token key={skill} label={skill} />
          ))}
        </HStack>
      ) : null}
      <Button variant="primary" size="lg" href={installLink(profile.shareCode)} label={messages.getYourOwn} />
    </VStack>
  );
}

function ProfileSkeleton() {
  return (
    <VStack gap={4} hAlign="center">
      <Skeleton width={128} height={128} radius="rounded" />
      <Skeleton width="60%" height={32} />
      <Skeleton width="40%" height={20} />
    </VStack>
  );
}
