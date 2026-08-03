import { collection, doc, serverTimestamp, writeBatch } from "firebase/firestore";
import { db } from "../firebase";

/**
 * Mid-match umpiring handoff — mirrors mobile's
 * MatchRemoteDatasource.transferUmpire. `matches.umpireId` is the sole
 * source of truth firestore.rules checks (see isUmpireForMatch), so
 * updating it atomically revokes the outgoing umpire's access in the
 * same write that grants the incoming one's; `umpireLog` is an
 * append-only audit trail, not itself a source of scoring permission.
 *
 * [isInitial]: true for the very first assignment (made from the
 * openers step in live scoring, while `umpireId` is still null —
 * firestore.rules allows that write from any signed-in user, not just
 * the current umpire/admin). false for a genuine mid-match handoff,
 * which only the current umpire/admin may make.
 */
export function useTransferUmpire() {
  return async (
    matchId: string,
    newUmpireId: string,
    transferredBy: string,
    isInitial = false,
  ) => {
    const batch = writeBatch(db);
    const matchRef = doc(db, "matches", matchId);
    batch.update(matchRef, { umpireId: newUmpireId });
    batch.set(doc(collection(matchRef, "umpireLog")), {
      umpireId: newUmpireId,
      assignedBy: transferredBy,
      action: isInitial ? "initial" : "transfer",
      assignedAt: serverTimestamp(),
    });
    await batch.commit();
  };
}
