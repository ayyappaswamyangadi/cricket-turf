import { useMemo } from "react";
import { collection, orderBy, query } from "firebase/firestore";
import { db } from "../firebase";
import { useCollection } from "./useCollection";
import type { Match } from "../types/firestore";

/** Newest-created first — matches how MatchesPage (both admin and player)
 * list matches, so a just-created match always surfaces at the top
 * regardless of the (possibly future- or past-dated) match date itself. */
export function useMatches() {
  const q = useMemo(
    () => query(collection(db, "matches"), orderBy("createdAt", "desc")),
    [],
  );
  return useCollection<Match>(q, (id, data) => ({ id, ...(data as Omit<Match, "id">) }));
}
