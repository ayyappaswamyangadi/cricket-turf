import { deleteDoc, doc, serverTimestamp, setDoc } from "firebase/firestore";
import { db } from "../firebase";
import { useAuth } from "./useAuth";
import { deliveryDocId, replayWithCorrectedRuns } from "../lib/scoring/replayEngine";
import type { Delivery } from "../types/firestore";

/**
 * Admin-only ball-run correction, mirroring mobile's standalone
 * editHistoricalDeliveryRuns (works on any over, any innings status —
 * no live-scoring session needed). Writes back only what changed: every
 * delivery from the edit point onward whose striker/non-striker may have
 * shifted due to the rotation cascade, and deletes any trailing delivery
 * that a corrected chase means should never have been bowled.
 * `innings/{id}`'s runs/wickets/overs summary is NOT touched here — the
 * onBallWrite Cloud Function trigger recomputes it automatically from
 * the `balls` collection whenever a ball doc changes.
 */
export function useCorrectDelivery() {
  const { user } = useAuth();

  return async (
    matchId: string,
    inningsId: string,
    deliveries: Delivery[],
    options: { totalOvers: number; maxWickets: number; target?: number | null },
    edit: { overNumber: number; ballInOverSeq: number; rebowlSeq: number; newRuns: number },
  ) => {
    const editIndex = deliveries.findIndex(
      (d) =>
        d.overNumber === edit.overNumber &&
        d.ballInOverSeq === edit.ballInOverSeq &&
        d.rebowlSeq === edit.rebowlSeq,
    );
    if (editIndex === -1) return;

    const corrected = replayWithCorrectedRuns(deliveries, options, edit);
    const recordedBy = user?.uid ?? "web-admin";

    for (const d of corrected.slice(editIndex)) {
      const id = deliveryDocId(inningsId, d);
      await setDoc(doc(db, "balls", id), {
        matchId,
        inningsId,
        overNumber: d.overNumber,
        ballInOverSeq: d.ballInOverSeq,
        rebowlSeq: d.rebowlSeq,
        displaySequence: d.displaySequence,
        strikerId: d.strikerId,
        nonStrikerId: d.nonStrikerId,
        bowlerId: d.bowlerId,
        outcome: d.outcome,
        runsOffBat: d.runsOffBat,
        extraRuns: d.extraRuns,
        totalRuns: d.totalRuns,
        isLegalDelivery: d.isLegalDelivery,
        dismissal: d.dismissal,
        recordedBy,
        timestamp: serverTimestamp(),
      });
    }
    for (const d of deliveries.slice(corrected.length)) {
      await deleteDoc(doc(db, "balls", deliveryDocId(inningsId, d)));
    }
  };
}
