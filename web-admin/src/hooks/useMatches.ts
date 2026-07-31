import { useMemo } from "react";
import { collection, orderBy, query } from "firebase/firestore";
import { db } from "../firebase";
import { useCollection } from "./useCollection";
import type { Match } from "../types/firestore";

export function useMatches() {
  const q = useMemo(
    () => query(collection(db, "matches"), orderBy("date", "desc")),
    [],
  );
  return useCollection<Match>(q, (id, data) => ({ id, ...(data as Omit<Match, "id">) }));
}
