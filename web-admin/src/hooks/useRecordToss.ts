import { doc, serverTimestamp, updateDoc } from "firebase/firestore";
import { db } from "../firebase";

/** Records the toss and flips the match live — mirrors mobile's
 * MatchRemoteDatasource.recordToss. Any signed-in user may call this
 * (firestore.rules allows a `matches` update from anyone while
 * `umpireId` is still unset — see isMatchAwaitingUmpire), same as the
 * toss screen on mobile. */
export function useRecordToss() {
  return async (
    matchId: string,
    toss: { winnerTeamId: string; decision: "bat" | "bowl"; battingFirstTeamId: string },
  ) => {
    await updateDoc(doc(db, "matches", matchId), {
      toss: { winnerTeamId: toss.winnerTeamId, decision: toss.decision },
      battingFirstTeamId: toss.battingFirstTeamId,
      currentInningsNo: 1,
      status: "live",
      liveStartedAt: serverTimestamp(),
    });
  };
}
