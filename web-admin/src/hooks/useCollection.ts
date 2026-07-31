import { useEffect, useState } from "react";
import { onSnapshot, type Query, type DocumentData } from "firebase/firestore";

/** Generic real-time collection-query subscription, used by every
 * feature-specific hook below (usePlayers, useMatches, ...) so they only
 * need to supply the query and the doc-to-entity mapper. */
export function useCollection<T>(
  query: Query<DocumentData> | null,
  mapDoc: (id: string, data: DocumentData) => T,
): { data: T[]; loading: boolean; error: Error | null } {
  const [data, setData] = useState<T[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<Error | null>(null);

  useEffect(() => {
    if (!query) {
      setData([]);
      setLoading(false);
      return;
    }
    setLoading(true);
    const unsubscribe = onSnapshot(
      query,
      (snap) => {
        setData(snap.docs.map((d) => mapDoc(d.id, d.data())));
        setLoading(false);
      },
      (err) => {
        setError(err);
        setLoading(false);
      },
    );
    return unsubscribe;
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [query]);

  return { data, loading, error };
}
