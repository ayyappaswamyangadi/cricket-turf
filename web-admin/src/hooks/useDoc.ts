import { useEffect, useState } from "react";
import { onSnapshot, type DocumentReference, type DocumentData } from "firebase/firestore";

/** Generic real-time single-document subscription — the useCollection.ts
 * of doc reads, used wherever a page needs one doc rather than a query
 * (e.g. a specific match, or one innings summary). */
export function useDoc<T>(
  ref: DocumentReference<DocumentData> | null,
  mapDoc: (id: string, data: DocumentData) => T,
): { data: T | null; loading: boolean; error: Error | null } {
  const [data, setData] = useState<T | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<Error | null>(null);

  useEffect(() => {
    if (!ref) {
      setData(null);
      setLoading(false);
      return;
    }
    setLoading(true);
    const unsubscribe = onSnapshot(
      ref,
      (snap) => {
        setData(snap.exists() ? mapDoc(snap.id, snap.data()) : null);
        setLoading(false);
      },
      (err) => {
        setError(err);
        setLoading(false);
      },
    );
    return unsubscribe;
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [ref?.path]);

  return { data, loading, error };
}
