import * as admin from "firebase-admin";

export type NotificationType =
  | "match_created"
  | "match_starting"
  | "live_score_update"
  | "match_finished"
  | "turf_payment_pending"
  | "bet_settlement_pending";

/**
 * Writes the in-app `notifications` doc (source of truth / inbox) and then
 * best-effort fans out FCM push to each target player's registered tokens.
 * A failed push must never fail the caller's transaction — the in-app doc
 * is what matters; push is a convenience on top of it.
 */
export async function notify(params: {
  type: NotificationType;
  title: string;
  body: string;
  matchId?: string | null;
  targetPlayerIds?: string[] | null;
  data?: Record<string, string>;
}): Promise<void> {
  const db = admin.firestore();

  const notificationDoc = {
    type: params.type,
    title: params.title,
    body: params.body,
    matchId: params.matchId ?? null,
    targetPlayerIds: params.targetPlayerIds ?? null,
    data: params.data ?? {},
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
  };
  await db.collection("notifications").add(notificationDoc);

  const tokens = await collectTokens(db, params.targetPlayerIds ?? null);
  if (tokens.length === 0) return;

  try {
    await admin.messaging().sendEachForMulticast({
      tokens,
      notification: {title: params.title, body: params.body},
      data: {type: params.type, matchId: params.matchId ?? "", ...params.data},
    });
  } catch (err) {
    // Push failures are logged, not thrown — the in-app notification already
    // succeeded and is the source of truth.
    console.error("FCM send failed", err);
  }
}

async function collectTokens(
  db: admin.firestore.Firestore,
  targetPlayerIds: string[] | null
): Promise<string[]> {
  const playersSnap = targetPlayerIds
    ? await Promise.all(
      targetPlayerIds.map((id) => db.collection("players").doc(id).get())
    )
    : (await db.collection("players").where("isActive", "==", true).get()).docs;

  const tokens: string[] = [];
  for (const doc of playersSnap) {
    const data = doc.data();
    if (data?.fcmTokens) tokens.push(...(data.fcmTokens as string[]));
  }
  return tokens;
}
