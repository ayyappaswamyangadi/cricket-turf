import {getFirestore} from "firebase-admin/firestore";
import {onDocumentWritten} from "firebase-functions/v2/firestore";

import {completeMatch} from "../lib/matchCompletion";
import {notify} from "../lib/notify";

/**
 * Fires the lifecycle notifications ("match created", "match starting") and
 * delegates to `completeMatch` exactly once when status transitions into
 * `completed`. A single trigger on the whole doc (rather than one per
 * status value) keeps the "did this transition already happen" check in
 * one place, avoiding duplicate side effects if the doc is written again
 * with the same status (e.g. an unrelated field edit).
 */
export const onMatchWrite = onDocumentWritten("matches/{matchId}", async (event) => {
  const before = event.data?.before.data();
  const after = event.data?.after.data();
  if (!after) return; // deleted
  const matchId = event.params.matchId;

  if (!before) {
    await notify({
      type: "match_created",
      title: `New match: ${after.name}`,
      body: `${after.venue} — ${after.date.toDate().toDateString()}`,
      matchId,
      targetPlayerIds: after.playerIds ?? null,
    });
    return;
  }

  if (before.status !== after.status) {
    if (after.status === "live" && before.status !== "live") {
      await notify({
        type: "match_starting",
        title: `${after.name} is starting`,
        body: "Live scoring has begun.",
        matchId,
        targetPlayerIds: after.playerIds ?? null,
      });
    }
    if (after.status === "completed" && before.status !== "completed") {
      await completeMatch(getFirestore(), matchId);
    }
  }
});
