import { useMemo } from "react";
import { collection, doc, orderBy, query } from "firebase/firestore";
import { db } from "../firebase";
import { useDoc } from "./useDoc";
import { useCollection } from "./useCollection";
import type { InningsSummary, Match, Team, UmpireLogEntry } from "../types/firestore";

/** Everything the admin "Match Log" detail page needs for one match:
 * the match doc itself, both team rosters, both innings' authoritative
 * summaries, and the full umpire assignment/transfer history — combined
 * here rather than in the page component so the page stays presentation-
 * only. */
export function useMatchLog(matchId: string | undefined) {
  const matchRef = useMemo(() => (matchId ? doc(db, "matches", matchId) : null), [matchId]);
  const match = useDoc<Match>(matchRef, (id, data) => ({
    id,
    ...(data as Omit<Match, "id">),
  }));

  const teamARef = useMemo(
    () => (match.data?.teamAId ? doc(db, "teams", match.data.teamAId) : null),
    [match.data?.teamAId],
  );
  const teamBRef = useMemo(
    () => (match.data?.teamBId ? doc(db, "teams", match.data.teamBId) : null),
    [match.data?.teamBId],
  );
  const teamA = useDoc<Team>(teamARef, (id, data) => ({ id, ...(data as Omit<Team, "id">) }));
  const teamB = useDoc<Team>(teamBRef, (id, data) => ({ id, ...(data as Omit<Team, "id">) }));

  const innings1Ref = useMemo(
    () => (matchId ? doc(db, "innings", `${matchId}_1`) : null),
    [matchId],
  );
  const innings2Ref = useMemo(
    () => (matchId ? doc(db, "innings", `${matchId}_2`) : null),
    [matchId],
  );
  const innings1 = useDoc<InningsSummary>(innings1Ref, (id, data) => ({
    id,
    ...(data as Omit<InningsSummary, "id">),
  }));
  const innings2 = useDoc<InningsSummary>(innings2Ref, (id, data) => ({
    id,
    ...(data as Omit<InningsSummary, "id">),
  }));

  const umpireLogQuery = useMemo(
    () =>
      matchId
        ? query(collection(db, "matches", matchId, "umpireLog"), orderBy("assignedAt", "asc"))
        : null,
    [matchId],
  );
  const umpireLog = useCollection<UmpireLogEntry>(umpireLogQuery, (id, data) => ({
    id,
    ...(data as Omit<UmpireLogEntry, "id">),
  }));

  return {
    match,
    teamA,
    teamB,
    innings1,
    innings2,
    umpireLog,
    loading: match.loading || teamA.loading || teamB.loading,
  };
}
