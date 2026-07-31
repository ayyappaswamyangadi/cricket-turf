import { useMemo } from "react";
import { collection, orderBy, query } from "firebase/firestore";
import { db } from "../firebase";
import { useCollection } from "./useCollection";
import type { Player } from "../types/firestore";

export function usePlayers() {
  const q = useMemo(() => query(collection(db, "players"), orderBy("name")), []);
  return useCollection<Player>(q, (id, data) => ({ id, ...(data as Omit<Player, "id">) }));
}
