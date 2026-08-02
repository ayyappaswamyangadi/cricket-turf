import { useMemo } from "react";
import { collection, orderBy, query, where } from "firebase/firestore";
import { db } from "../firebase";
import { useCollection } from "./useCollection";
import { useAuth } from "./useAuth";
import type { Bet } from "../types/firestore";

/** Every bet the signed-in player has taken part in — mirrors mobile's
 * BetRemoteDatasource.watchMyBets. */
export function useMyBets() {
  const { user } = useAuth();
  const uid = user?.uid ?? null;

  const q = useMemo(
    () =>
      uid
        ? query(
            collection(db, "bets"),
            where("participantIds", "array-contains", uid),
            orderBy("createdAt", "desc"),
          )
        : null,
    [uid],
  );

  return useCollection<Bet>(q, (id, data) => ({ id, ...(data as Omit<Bet, "id">) }));
}
