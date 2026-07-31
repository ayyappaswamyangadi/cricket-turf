import * as admin from "firebase-admin";

import {notify} from "./notify";

interface MatchDoc {
  turfId: string;
  playerIds: string[];
  turfHoursPlayed: number | null;
}

/**
 * Splits a match's turf cost evenly across every player who played, creates
 * one `pending` `payments` doc per player, and bumps each player's
 * `turf.totalDue`/`turf.pendingAmount`. Runs once, when a match transitions
 * to `completed` and has `turfHoursPlayed` set.
 */
export async function applyTurfSplit(
  db: admin.firestore.Firestore,
  matchId: string,
  match: MatchDoc
): Promise<void> {
  if (!match.turfHoursPlayed || match.playerIds.length === 0) return;

  const turfSnap = await db.collection("turf").doc(match.turfId).get();
  const ratePerHour = (turfSnap.data()?.ratePerHour as number) ?? 500;
  const turfCostTotal = match.turfHoursPlayed * ratePerHour;
  const amountPerPlayer = turfCostTotal / match.playerIds.length;

  const batch = db.batch();
  batch.set(
    db.collection("matches").doc(matchId),
    {turfCostTotal},
    {merge: true}
  );

  for (const playerId of match.playerIds) {
    const paymentRef = db.collection("payments").doc(`${matchId}_${playerId}`);
    batch.set(paymentRef, {
      playerId,
      matchId,
      turfId: match.turfId,
      amount: amountPerPlayer,
      status: "pending",
      paidAt: null,
      markedPaidBy: null,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    const playerRef = db.collection("players").doc(playerId);
    batch.set(
      playerRef,
      {
        turf: {
          totalDue: admin.firestore.FieldValue.increment(amountPerPlayer),
          pendingAmount: admin.firestore.FieldValue.increment(amountPerPlayer),
        },
      },
      {merge: true}
    );
  }

  await batch.commit();

  await notify({
    type: "turf_payment_pending",
    title: "Turf payment due",
    body: `₹${amountPerPlayer.toFixed(0)} is due for the match on ${matchId}.`,
    matchId,
    targetPlayerIds: match.playerIds,
  });
}
