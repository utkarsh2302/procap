import { Button } from "@astryxdesign/core/Button";
import { Heading } from "@astryxdesign/core/Heading";
import { HStack } from "@astryxdesign/core/HStack";
import { Item } from "@astryxdesign/core/Item";
import { Link } from "@astryxdesign/core/Link";
import { List } from "@astryxdesign/core/List";
import { Text } from "@astryxdesign/core/Text";
import { Thumbnail } from "@astryxdesign/core/Thumbnail";
import { Token } from "@astryxdesign/core/Token";
import { VStack } from "@astryxdesign/core/VStack";
import { supabaseEnv } from "../../../../lib/supabase/server";
import { messages } from "../../../../messages/en";
import { ActionForm } from "../action-form";
import { resolveReports } from "../actions";
import { staffSession } from "../staff-access";

const m = messages.admin;

type ReportedItem = {
  subject_type: keyof typeof m.subjectTypes;
  subject_id: string;
  report_count: number;
  reasons: (keyof typeof m.reasons)[];
  author_name: string | null;
  content: string;
  held: boolean;
  /** Storage paths: a post's photos (public bucket) or a message's photo or voice note (private, signed below). */
  media: string[];
};

/** Reported posts, comments and messages, most-reported first, each decided with one button. */
export default async function ReportsPage() {
  const { supabase } = await staffSession();
  const { data, error } = await supabase.rpc("moderation_queue");
  if (error?.code === "42501") return <Text>{m.notAllowed}</Text>;
  if (error) throw error;
  const items = data as ReportedItem[];
  const mediaUrls = await reportedMediaUrls(supabase, items);
  return (
    <VStack gap={4}>
      <Heading level={1}>{m.reports}</Heading>
      {items.length === 0 ? <Text>{m.reportsEmpty}</Text> : null}
      <List hasDividers>
        {items.map((item) => (
          <Item
            key={`${item.subject_type}:${item.subject_id}`}
            align="start"
            label={item.content}
            description={
              <HStack gap={2} wrap="wrap">
                <Text color="secondary">
                  {m.subjectTypes[item.subject_type]} · {item.author_name ?? ""} · {item.report_count} {m.reportCount}
                </Text>
                {item.reasons.map((reason) => (
                  <Token key={reason} label={m.reasons[reason]} />
                ))}
                {item.held ? <Token label={m.held} color="orange" /> : null}
                {item.media.map((path) => {
                  const url = mediaUrls.get(path);
                  if (!url) return null;
                  // A voice note plays in the browser's own player; Astryx has no audio component.
                  if (path.endsWith(".m4a")) return <audio key={path} controls src={url} aria-label={m.voiceNote} />;
                  return (
                    <Link key={path} href={url} isExternalLink label={m.openPhoto}>
                      <Thumbnail src={url} alt={m.openPhoto} />
                    </Link>
                  );
                })}
              </HStack>
            }
            endContent={
              <ActionForm action={resolveReports.bind(null, item.subject_type, item.subject_id)}>
                <HStack gap={2}>
                  <Button type="submit" name="action" value="remove" variant="destructive" label={m.remove} />
                  <Button type="submit" name="action" value="warn" label={m.warn} />
                  <Button type="submit" name="action" value="dismiss" variant="ghost" label={m.dismiss} />
                </HStack>
              </ActionForm>
            }
          />
        ))}
      </List>
    </VStack>
  );
}

/** Links to the reported files. Post photos are public; chat files are signed for five minutes with the moderator's
 * own session, which the storage rules allow only while the message has open reports. */
async function reportedMediaUrls(
  supabase: Awaited<ReturnType<typeof staffSession>>["supabase"],
  items: ReportedItem[],
): Promise<Map<string, string>> {
  const { url } = supabaseEnv();
  const urls = new Map<string, string>();
  const chatPaths: string[] = [];
  for (const item of items) {
    for (const path of item.media) {
      if (item.subject_type === "post") urls.set(path, `${url}/storage/v1/object/public/post-photos/${path}`);
      else chatPaths.push(path);
    }
  }
  if (chatPaths.length === 0) return urls;
  const { data, error } = await supabase.storage.from("chat-media").createSignedUrls(chatPaths, 300);
  if (error) throw error;
  for (const link of data) {
    if (link.path && link.signedUrl) urls.set(link.path, link.signedUrl);
  }
  return urls;
}
