import { useMemo } from "react";
import {
  addDoc,
  collection,
  doc,
  orderBy,
  query,
  serverTimestamp,
  updateDoc,
} from "firebase/firestore";
import { db } from "../firebase";
import { useCollection } from "./useCollection";
import type { TurfVenue } from "../types/firestore";

export function useTurfs() {
  const q = useMemo(() => query(collection(db, "turf"), orderBy("name")), []);
  const result = useCollection<TurfVenue>(q, (id, data) => ({
    id,
    ...(data as Omit<TurfVenue, "id">),
  }));

  const createTurf = async (input: { name: string; address?: string; ratePerHour: number }) => {
    const ref = await addDoc(collection(db, "turf"), {
      name: input.name,
      address: input.address ?? null,
      ratePerHour: input.ratePerHour,
      createdAt: serverTimestamp(),
    });
    return ref.id;
  };

  // Rate editing is the one turf-CRUD capability the mobile app doesn't
  // expose (see mobile/lib/features/turf/presentation/screens/turf_screen.dart's
  // doc comment) — this is where it lives.
  const updateRate = async (turfId: string, ratePerHour: number) => {
    await updateDoc(doc(db, "turf", turfId), { ratePerHour });
  };

  return { ...result, createTurf, updateRate };
}
