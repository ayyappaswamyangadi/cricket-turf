import { useMemo } from "react";
import { doc } from "firebase/firestore";
import { db } from "../firebase";
import { useDoc } from "./useDoc";
import { useAuth } from "./useAuth";
import type { Player } from "../types/firestore";

/** The signed-in user's own player doc — backs the profile page. */
export function useCurrentPlayer() {
  const { user } = useAuth();
  const uid = user?.uid ?? null;

  const ref = useMemo(() => (uid ? doc(db, "players", uid) : null), [uid]);

  return useDoc<Player>(ref, (id, data) => ({ id, ...(data as Omit<Player, "id">) }));
}
