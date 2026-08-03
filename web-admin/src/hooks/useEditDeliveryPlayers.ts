import { doc, setDoc } from "firebase/firestore";
import { db } from "../firebase";
import { deliveryDocId } from "../lib/scoring/replayEngine";
import type { Delivery, Dismissal } from "../types/firestore";

/**
 * Admin correction for *who* a historical ball is attributed to — the
 * striker, non-striker, bowler, and (for a wicket ball) which batsman was
 * actually dismissed. Unlike useCorrectDelivery's run correction, this
 * never needs to re-simulate later deliveries: every `balls` doc already
 * carries its own independently-recorded striker/non-striker/bowler
 * (ReplayEngine.replay trusts each delivery's own fields directly rather
 * than re-deriving them from the previous ball), and every scorecard
 * aggregation (scorecardCalculator.ts) reads those same per-ball fields
 * directly — so patching just this one doc is enough to move its runs/
 * wicket credit to the corrected player, with nothing downstream to fix.
 */
export function useEditDeliveryPlayers() {
  return async (
    matchId: string,
    inningsId: string,
    delivery: Delivery,
    edits: {
      strikerId: string;
      nonStrikerId: string;
      bowlerId: string;
      dismissal: Dismissal | null;
    },
  ) => {
    const id = deliveryDocId(inningsId, delivery);
    await setDoc(
      doc(db, "balls", id),
      {
        matchId,
        inningsId,
        strikerId: edits.strikerId,
        nonStrikerId: edits.nonStrikerId,
        bowlerId: edits.bowlerId,
        dismissal: edits.dismissal,
      },
      { merge: true },
    );
  };
}
