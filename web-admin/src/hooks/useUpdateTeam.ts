import { doc, updateDoc } from "firebase/firestore";
import { db } from "../firebase";

/** Admin-only team name correction — e.g. fixing a typo entered at match
 * creation. Player rosters/captaincy are unaffected. */
export function useUpdateTeam() {
  return async (teamId: string, name: string) => {
    await updateDoc(doc(db, "teams", teamId), { name });
  };
}
