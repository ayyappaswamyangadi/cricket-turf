import { useMemo } from "react";
import { doc } from "firebase/firestore";
import { db } from "../firebase";
import { useDoc } from "./useDoc";
import type { Match, Team } from "../types/firestore";

/** A match doc plus both of its team rosters — the player-facing subset
 * of what useMatchLog.ts fetches for the admin match-log page. */
export function useMatchWithTeams(matchId: string | undefined) {
  const matchRef = useMemo(() => (matchId ? doc(db, "matches", matchId) : null), [matchId]);
  const match = useDoc<Match>(matchRef, (id, data) => ({ id, ...(data as Omit<Match, "id">) }));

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

  return { match, teamA, teamB, loading: match.loading || teamA.loading || teamB.loading };
}
