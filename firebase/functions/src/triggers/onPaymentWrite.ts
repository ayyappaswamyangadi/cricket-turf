import * as admin from "firebase-admin";
import {onDocumentUpdated} from "firebase-functions/v2/firestore";

/**
 * Keeps `players/{id}.turf.totalPaid`/`pendingAmount` in sync when an
 * admin marks a payment paid (or reverses that). `turfSplit.ts` already
 * increments `totalDue`/`pendingAmount` when the payment is first
 * created at match close — this is the other half, for the mark-paid
 * transition, which clients can trigger directly (firestore.rules lets
 * admins flip `status`/`paidAt`/`markedPaidBy` on an existing payment).
 */
export const onPaymentWrite = onDocumentUpdated("payments/{paymentId}", async (event) => {
  const before = event.data?.before.data();
  const after = event.data?.after.data();
  if (!before || !after || before.status === after.status) return;

  const db = admin.firestore();
  const playerRef = db.collection("players").doc(after.playerId);
  const amount = after.amount as number;

  if (before.status === "pending" && after.status === "paid") {
    await playerRef.set(
      {
        turf: {
          totalPaid: admin.firestore.FieldValue.increment(amount),
          pendingAmount: admin.firestore.FieldValue.increment(-amount),
        },
      },
      {merge: true}
    );
  } else if (before.status === "paid" && after.status === "pending") {
    // Reversal (admin correcting a mistaken mark-paid).
    await playerRef.set(
      {
        turf: {
          totalPaid: admin.firestore.FieldValue.increment(-amount),
          pendingAmount: admin.firestore.FieldValue.increment(amount),
        },
      },
      {merge: true}
    );
  }
});
