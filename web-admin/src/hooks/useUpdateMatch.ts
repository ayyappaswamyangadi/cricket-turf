import { doc, Timestamp, updateDoc } from "firebase/firestore";
import { db } from "../firebase";
import type { MatchResult } from "../types/firestore";

export interface MatchFieldEdits {
  name: string;
  venue: string;
  date: Date;
  overs: number;
  result: MatchResult | null;
}

export function useUpdateMatch() {
  return async (matchId: string, edits: MatchFieldEdits) => {
    await updateDoc(doc(db, "matches", matchId), {
      name: edits.name,
      venue: edits.venue,
      date: Timestamp.fromDate(edits.date),
      overs: edits.overs,
      result: edits.result,
    });
  };
}
