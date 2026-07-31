import { useEffect, useState } from "react";
import { doc, onSnapshot } from "firebase/firestore";
import { db } from "../firebase";
import type { StatisticsSnapshot } from "../types/firestore";

export function useStatistics(periodKey: string) {
  const [data, setData] = useState<StatisticsSnapshot | null>(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    setLoading(true);
    return onSnapshot(doc(db, "statistics", periodKey), (snap) => {
      setData(snap.exists() ? (snap.data() as StatisticsSnapshot) : null);
      setLoading(false);
    });
  }, [periodKey]);

  return { data, loading };
}
