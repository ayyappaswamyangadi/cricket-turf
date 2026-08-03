import { doc, getDoc, updateDoc } from "firebase/firestore";
import { db } from "../firebase";

/**
 * Admin correction for a match's toss record — e.g. the umpire tapped the
 * wrong team when recording it live. Recomputes `battingFirstTeamId`
 * consistently from the new winner/decision (same rule as useRecordToss),
 * and — since the actual players who batted/bowled are tracked per-ball
 * by player id, never by team — also relabels `battingTeamId`/
 * `bowlingTeamId` on innings 1/2 (swapped for innings 2) if those docs
 * already exist, so the roster/team-name display for scoring already in
 * progress stays consistent with the corrected toss instead of pointing
 * at the wrong side.
 */
export function useUpdateToss() {
  return async (
    matchId: string,
    teamAId: string,
    teamBId: string,
    toss: { winnerTeamId: string; decision: "bat" | "bowl" },
  ) => {
    const battingFirstTeamId =
      toss.decision === "bat" ? toss.winnerTeamId : toss.winnerTeamId === teamAId ? teamBId : teamAId;
    const bowlingFirstTeamId = battingFirstTeamId === teamAId ? teamBId : teamAId;

    await updateDoc(doc(db, "matches", matchId), {
      toss: { winnerTeamId: toss.winnerTeamId, decision: toss.decision },
      battingFirstTeamId,
    });

    const innings1Ref = doc(db, "innings", `${matchId}_1`);
    const innings1Snap = await getDoc(innings1Ref);
    if (innings1Snap.exists()) {
      await updateDoc(innings1Ref, {
        battingTeamId: battingFirstTeamId,
        bowlingTeamId: bowlingFirstTeamId,
      });
    }

    const innings2Ref = doc(db, "innings", `${matchId}_2`);
    const innings2Snap = await getDoc(innings2Ref);
    if (innings2Snap.exists()) {
      await updateDoc(innings2Ref, {
        battingTeamId: bowlingFirstTeamId,
        bowlingTeamId: battingFirstTeamId,
      });
    }
  };
}
