import { Button } from "@astryxdesign/core/Button";
import { Heading } from "@astryxdesign/core/Heading";
import { HStack } from "@astryxdesign/core/HStack";
import { Item } from "@astryxdesign/core/Item";
import { List } from "@astryxdesign/core/List";
import { Text } from "@astryxdesign/core/Text";
import { Token } from "@astryxdesign/core/Token";
import { VStack } from "@astryxdesign/core/VStack";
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
};

/** Reported posts, comments and messages, most-reported first, each decided with one button. */
export default async function ReportsPage() {
  const { supabase } = await staffSession();
  const { data, error } = await supabase.rpc("moderation_queue");
  if (error?.code === "42501") return <Text>{m.notAllowed}</Text>;
  if (error) throw error;
  const items = data as ReportedItem[];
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
