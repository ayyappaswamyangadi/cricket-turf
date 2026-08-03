import { doc, serverTimestamp, updateDoc } from "firebase/firestore";
import { db } from "../firebase";

/**
 * Un-pauses a match that useLiveScoring auto-paused for running over an
 * hour — firestore.rules only lets admin make this specific transition
 * (matches/{id}'s update rule blocks anyone else from changing `status`
 * away from `paused`), matching the product rule that only an admin, not
 * the umpire, may restart it. `liveStartedAt` is reset to now rather than
 * left at the original start time, so the restarted match gets a fresh
 * hour instead of immediately re-triggering the same pause.
 */
export function useRestartMatch() {
  return async (matchId: string) => {
    await updateDoc(doc(db, "matches", matchId), {
      status: "live",
      liveStartedAt: serverTimestamp(),
    });
  };
}
