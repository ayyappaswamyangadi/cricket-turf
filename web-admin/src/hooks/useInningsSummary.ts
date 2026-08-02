import { useMemo } from "react";
import { doc } from "firebase/firestore";
import { db } from "../firebase";
import { useDoc } from "./useDoc";
import type { InningsSummary } from "../types/firestore";

export function useInningsSummary(inningsId: string | null) {
  const ref = useMemo(() => (inningsId ? doc(db, "innings", inningsId) : null), [inningsId]);
  return useDoc<InningsSummary>(ref, (id, data) => ({ id, ...(data as Omit<InningsSummary, "id">) }));
}
