import { useMemo } from "react";
import { collection, orderBy, query, where } from "firebase/firestore";
import { db } from "../firebase";
import { useCollection } from "./useCollection";
import type { Payment } from "../types/firestore";

export function usePendingPayments() {
  const q = useMemo(
    () => query(collection(db, "payments"), where("status", "==", "pending")),
    [],
  );
  return useCollection<Payment>(q, (id, data) => ({ id, ...(data as Omit<Payment, "id">) }));
}

export function useAllPayments() {
  const q = useMemo(
    () => query(collection(db, "payments"), orderBy("createdAt", "desc")),
    [],
  );
  return useCollection<Payment>(q, (id, data) => ({ id, ...(data as Omit<Payment, "id">) }));
}
