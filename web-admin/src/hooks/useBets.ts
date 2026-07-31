import { useMemo } from "react";
import { collection, orderBy, query } from "firebase/firestore";
import { db } from "../firebase";
import { useCollection } from "./useCollection";
import type { Bet } from "../types/firestore";

export function useBets() {
  const q = useMemo(
    () => query(collection(db, "bets"), orderBy("createdAt", "desc")),
    [],
  );
  return useCollection<Bet>(q, (id, data) => ({ id, ...(data as Omit<Bet, "id">) }));
}
