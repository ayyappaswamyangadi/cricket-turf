import { httpsCallable } from "firebase/functions";
import { functions } from "../firebase";

/**
 * Calls the deleteMatch Cloud Function — not a client-side Firestore
 * batch — because a completed match's career stats, matchPlayerStats
 * snapshots, leaderboards, and turf payments all need reversing too
 * (matchCompletion.ts applies those as soon as a match completes), which
 * needs Admin-SDK-level writes across other players' docs that
 * firestore.rules would never grant a client directly. See
 * firebase/functions/src/callable/deleteMatch.ts for exactly what gets
 * removed and reversed.
 */
export function useDeleteMatch() {
  return async (matches: { id: string }[]) => {
    const callable = httpsCallable(functions, "deleteMatch");
    await Promise.all(matches.map((m) => callable({ matchId: m.id })));
  };
}
