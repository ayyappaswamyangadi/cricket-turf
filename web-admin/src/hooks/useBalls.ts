import { useMemo } from "react";
import { collection, orderBy, query, where } from "firebase/firestore";
import { db } from "../firebase";
import { useCollection } from "./useCollection";
import type { Delivery } from "../types/firestore";

export function useBalls(inningsId: string | null) {
  const q = useMemo(
    () =>
      inningsId
        ? query(
            collection(db, "balls"),
            where("inningsId", "==", inningsId),
            orderBy("displaySequence", "asc"),
          )
        : null,
    [inningsId],
  );
  return useCollection<Delivery>(q, (id, data) => ({ id, ...(data as Omit<Delivery, "id">) }));
}
