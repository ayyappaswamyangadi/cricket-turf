import * as admin from "firebase-admin";

import {BetDoc, settleBet} from "./betSettlement";
import {notify} from "./notify";
import {applyPlayerMatchStats} from "./playerStats";
import {recomputeStatistics} from "./statistics";
import {BallDoc} from "./types";
import {applyTurfSplit} from "./turfSplit";

interface MatchDoc {
  name: string;
  date: admin.firestore.Timestamp;
  venue: string;
  turfId: string;
  overs: number;
  teamAId: string;
  teamBId: string;
  playerIds: string[];
  umpireId: string;
  result: {
    winnerTeamId: string | null;
    margin: string;
    playerOfMatchId: string | null;
  } | null;
  turfHoursPlayed: number | null;
  /** Set by the client (live_scoring_screen's MVP-selection step) in the
   * same write that transitions status to `completed` — see
   * mobile/lib/features/live_scoring/data/datasources/live_scoring_remote_datasource.dart's
   * `completeMatch`. Not written directly to `result.playerOfMatchId`
   * from the client because `result` must stay null/absent until this
   * function computes winnerTeamId/margin below — an early partial write
   * to `result` would make it non-null and short-circuit that computation. */
  pendingMvpPlayerId?: string | null;
}

/**
 * Runs once when a match's `status` transitions to `completed`. Computes
 * the result (winner/margin) from the two innings if not already set,
 * then fans out to every side-effect that must happen exactly once:
 * player career stats, turf cost split, bet settlement, leaderboard
 * recompute, and the "match finished" notification.
 */
export async function completeMatch(
  db: admin.firestore.Firestore,
  matchId: string
): Promise<void> {
  const matchRef = db.collection("matches").doc(matchId);
  const matchSnap = await matchRef.get();
  const match = matchSnap.data() as MatchDoc | undefined;
  if (!match) return;

  const [innings1Snap, innings2Snap] = await Promise.all([
    db.collection("innings").doc(`${matchId}_1`).get(),
    db.collection("innings").doc(`${matchId}_2`).get(),
  ]);
  const innings1 = innings1Snap.data();
  const innings2 = innings2Snap.data();

  let result = match.result;
  if (!result && innings1 && innings2) {
    result = computeResult(innings1, innings2, match.pendingMvpPlayerId ?? null);
    await matchRef.set({result}, {merge: true});
  }

  const ballsSnap = await db
    .collection("balls")
    .where("matchId", "==", matchId)
    .get();
  const deliveries = ballsSnap.docs.map((d) => d.data() as BallDoc);

  await applyPlayerMatchStats(db, matchId, {...match, result}, deliveries);

  if (match.turfHoursPlayed) {
    await applyTurfSplit(db, matchId, match);
  }

  const betsSnap = await db
    .collection("bets")
    .where("matchId", "==", matchId)
    .where("status", "==", "open")
    .get();
  if (!betsSnap.empty && result?.winnerTeamId) {
    const winningSide = result.winnerTeamId === match.teamAId ? "A" : "B";
    await Promise.all(
      betsSnap.docs.map((d) =>
        settleBet(db, d.id, d.data() as BetDoc, winningSide)
      )
    );
  }

  await recordMatchHighsAndLows(db, matchId, innings1, innings2, result);
  await recomputeStatistics(db, match.date.toDate());

  await notify({
    type: "match_finished",
    title: `${match.name} finished`,
    body: result?.margin ?? "Match completed.",
    matchId,
    targetPlayerIds: match.playerIds,
  });
}

function computeResult(
  innings1: FirebaseFirestore.DocumentData,
  innings2: FirebaseFirestore.DocumentData,
  mvpPlayerId: string | null
): {winnerTeamId: string | null; margin: string; playerOfMatchId: string | null} {
  if (innings2.runs > innings1.runs) {
    const wicketsLeft = 10 - innings2.wickets;
    return {
      winnerTeamId: innings2.battingTeamId,
      margin: `won by ${wicketsLeft} wicket${wicketsLeft === 1 ? "" : "s"}`,
      playerOfMatchId: mvpPlayerId,
    };
  }
  if (innings1.runs > innings2.runs) {
    const runMargin = innings1.runs - innings2.runs;
    return {
      winnerTeamId: innings1.battingTeamId,
      margin: `won by ${runMargin} run${runMargin === 1 ? "" : "s"}`,
      playerOfMatchId: mvpPlayerId,
    };
  }
  return {winnerTeamId: null, margin: "Match tied", playerOfMatchId: mvpPlayerId};
}

async function recordMatchHighsAndLows(
  db: admin.firestore.Firestore,
  matchId: string,
  innings1: FirebaseFirestore.DocumentData | undefined,
  innings2: FirebaseFirestore.DocumentData | undefined,
  result: {winnerTeamId: string | null} | null
): Promise<void> {
  if (!innings1) return;
  const statsRef = db.collection("statistics").doc("overall");
  const current = (await statsRef.get()).data() ?? {};

  const updates: Record<string, unknown> = {};
  for (const [inningsNo, innings] of [
    [1, innings1],
    [2, innings2],
  ] as const) {
    if (!innings) continue;
    if (!current.highestTeamScore || innings.runs > current.highestTeamScore.runs) {
      updates.highestTeamScore = {matchId, teamId: innings.battingTeamId, runs: innings.runs};
    }
    if (!current.lowestTeamScore || innings.runs < current.lowestTeamScore.runs) {
      updates.lowestTeamScore = {matchId, teamId: innings.battingTeamId, runs: innings.runs};
    }
    if (
      inningsNo === 2 &&
      result?.winnerTeamId === innings.battingTeamId &&
      (!current.highestSuccessfulChase || innings.runs > current.highestSuccessfulChase.runs)
    ) {
      updates.highestSuccessfulChase = {matchId, runs: innings.runs};
    }
  }

  if (Object.keys(updates).length > 0) {
    await statsRef.set(updates, {merge: true});
  }
}
