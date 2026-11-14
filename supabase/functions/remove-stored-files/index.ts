// Deletes the stored files of people removed for good (queued by private.purge_deleted_accounts), a batch at a time,
// through the storage API, then clears them from the queue. Called daily by pg_cron with the service role key; any
// other caller (even with the public key, which the platform also accepts) is turned away.
import { createClient } from "npm:@supabase/supabase-js@2.45.4";

const batchSize = 500;

Deno.serve(async (request) => {
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  if (request.headers.get("Authorization") !== `Bearer ${serviceKey}`) return new Response("Forbidden", { status: 403 });
  const supabase = createClient(Deno.env.get("SUPABASE_URL")!, serviceKey);
  let removed = 0;
  for (;;) {
    const { data: queued, error } = await supabase
      .from("storage_cleanup_queue")
      .select("id, bucket_id, object_name")
      .order("id")
      .limit(batchSize);
    if (error) return Response.json({ removed, error: error.message }, { status: 500 });
    if (queued.length === 0) break;
    const buckets = Map.groupBy(queued, (row) => row.bucket_id);
    for (const [bucket, rows] of buckets) {
      // Removing a file that is already gone is not an error, so a retried run finishes cleanly.
      const { error: removeError } = await supabase.storage.from(bucket).remove(rows.map((row) => row.object_name));
      if (removeError) return Response.json({ removed, error: removeError.message }, { status: 500 });
      const { error: clearError } = await supabase.from("storage_cleanup_queue").delete().in("id", rows.map((row) => row.id));
      if (clearError) return Response.json({ removed, error: clearError.message }, { status: 500 });
      removed += rows.length;
    }
  }
  return Response.json({ removed });
});
