import * as admin from "firebase-admin";
import {HttpsError, onCall} from "firebase-functions/v2/https";

import {computePlayerMatchDeltas} from "../lib/playerStats";
import {recomputeStatistics} from "../lib/statistics";
import {BallDoc} from "../lib/types";

interface MatchDoc {
  date: admin.firestore.Timestamp;
  teamAId: string;
  teamBId: string;
  playerIds: string[];
  status: string;
  result: {winnerTeamId: string | null; playerOfMatchId: string | null} | null;
}

/**
 * Admin-only match deletion that actually undoes everything a completed
 * match caused — not just its own raw docs. `matches/{id}` transitioning
 * to `completed` fans out to `players.stats` (career totals), a
 * `matchPlayerStats` snapshot per player, `statistics` leaderboards, and
 * (if turf hours were recorded) `payments` + `players.turf` — see
 * matchCompletion.ts. Deleting only the match/innings/balls docs (what
 * MatchRemoteDatasource.deleteMatch/web-admin's useDeleteMatch used to do
 * on their own, client-side) left every one of those side effects
 * permanently baked into player career stats and leaderboards, as if the
 * deleted match had still been played.
 *
 * Bet settlements are the one thing NOT reversed — settleBet only ever
 * writes to the bet doc itself (see betSettlement.ts), never to a
 * player doc, so there's no player-facing number to undo; the bet is
 * simply left referencing a matchId that no longer resolves, same as
 * the pre-existing (documented) choice to leave `bets` docs alone
 * entirely, since firestore.rules has no delete permission for that
 * collection.
 */
export const deleteMatch = onCall<{matchId: string}>(async (request) => {
  if (request.auth?.token.role !== "admin") {
    throw new HttpsError("permission-denied", "Only an admin can delete a match.");
  }
  const {matchId} = request.data;
  if (!matchId) {
    throw new HttpsError("invalid-argument", "matchId is required.");
  }

  const db = admin.firestore();
  const matchRef = db.collection("matches").doc(matchId);
  const matchSnap = await matchRef.get();
  const match = matchSnap.data() as MatchDoc | undefined;
  if (!match) {
    throw new HttpsError("not-found", "Match not found.");
  }

  const ballsSnap = await db.collection("balls").where("matchId", "==", matchId).get();
  const deliveries = ballsSnap.docs.map((d) => d.data() as BallDoc);

  // Only a `completed` match ever had matchCompletion.ts's side effects
  // applied in the first place — a match deleted while still scheduled/
  // live/abandoned never touched players.stats, matchPlayerStats,
  // statistics, or payments, so there's nothing to reverse for it.
  if (match.status === "completed") {
    await reversePlayerStats(db, matchId, match, deliveries);
    await reverseTurfPayments(db, matchId);
    await recomputeStatistics(db, match.date.toDate());
  }

  const umpireLogSnap = await matchRef.collection("umpireLog").get();
  const batch = db.batch();
  for (const d of ballsSnap.docs) batch.delete(d.ref);
  for (const d of umpireLogSnap.docs) batch.delete(d.ref);
  batch.delete(db.collection("innings").doc(`${matchId}_1`));
  batch.delete(db.collection("innings").doc(`${matchId}_2`));
  batch.delete(db.collection("teams").doc(match.teamAId));
  batch.delete(db.collection("teams").doc(match.teamBId));
  batch.delete(matchRef);
  await batch.commit();

  return {success: true};
});

async function reversePlayerStats(
  db: admin.firestore.Firestore,
  matchId: string,
  match: MatchDoc,
  deliveries: BallDoc[]
): Promise<void> {
  const deltas = await computePlayerMatchDeltas(db, match, deliveries);
  if (deltas.size === 0) return;

  const batch = db.batch();
  for (const [playerId, delta] of deltas) {
    const ref = db.collection("players").doc(playerId);
    batch.set(
      ref,
      {
        stats: {
          totalMatches: admin.firestore.FieldValue.increment(-delta.totalMatches),
          matchesWon: admin.firestore.FieldValue.increment(-delta.matchesWon),
          matchesLost: admin.firestore.FieldValue.increment(-delta.matchesLost),
          runs: admin.firestore.FieldValue.increment(-delta.runs),
          ballsFaced: admin.firestore.FieldValue.increment(-delta.ballsFaced),
          fours: admin.firestore.FieldValue.increment(-delta.fours),
          sixes: admin.firestore.FieldValue.increment(-delta.sixes),
          ducks: admin.firestore.FieldValue.increment(-delta.ducks),
          timesOut: admin.firestore.FieldValue.increment(-delta.timesOut),
          wickets: admin.firestore.FieldValue.increment(-delta.wickets),
          ballsBowled: admin.firestore.FieldValue.increment(-delta.ballsBowled),
          runsConceded: admin.firestore.FieldValue.increment(-delta.runsConceded),
          catches: admin.firestore.FieldValue.increment(-delta.catches),
          runOuts: admin.firestore.FieldValue.increment(-delta.runOuts),
          playerOfMatchCount: admin.firestore.FieldValue.increment(-delta.playerOfMatchCount),
        },
      },
      {merge: true}
    );
    batch.delete(db.collection("matchPlayerStats").doc(`${matchId}_${playerId}`));
  }
  await batch.commit();

  // highestScore is a running max, not a sum — can't be "un-incremented".
  // Recompute it (and the ratios that depend on the now-decremented
  // totals) from a fresh read, same as applyPlayerMatchStats's own
  // second pass, but sourcing the new highest from whatever
  // matchPlayerStats rows this player has left now that this match's
  // has been deleted.
  await Promise.all(
    Array.from(deltas.keys()).map(async (playerId) => {
      const ref = db.collection("players").doc(playerId);
      const [playerSnap, remainingMatches] = await Promise.all([
        ref.get(),
        db.collection("matchPlayerStats").where("playerId", "==", playerId).get(),
      ]);
      const stats = playerSnap.data()?.stats ?? {};
      const highestScore = remainingMatches.docs.reduce(
        (max, d) => Math.max(max, (d.data().runs as number) ?? 0),
        0
      );
      const strikeRate = stats.ballsFaced > 0 ? (stats.runs * 100) / stats.ballsFaced : 0;
      const economy = stats.ballsBowled > 0 ? stats.runsConceded / (stats.ballsBowled / 6) : 0;
      const average = stats.timesOut > 0 ? stats.runs / stats.timesOut : stats.runs;
      await ref.set({stats: {highestScore, strikeRate, economy, average}}, {merge: true});
    })
  );
}

async function reverseTurfPayments(db: admin.firestore.Firestore, matchId: string): Promise<void> {
  const paymentsSnap = await db.collection("payments").where("matchId", "==", matchId).get();
  if (paymentsSnap.empty) return;

  const batch = db.batch();
  for (const doc of paymentsSnap.docs) {
    const payment = doc.data();
    const amount = payment.amount as number;
    const playerRef = db.collection("players").doc(payment.playerId as string);
    if (payment.status === "paid") {
      batch.set(
        playerRef,
        {
          turf: {
            totalDue: admin.firestore.FieldValue.increment(-amount),
            totalPaid: admin.firestore.FieldValue.increment(-amount),
          },
        },
        {merge: true}
      );
    } else {
      batch.set(
        playerRef,
        {
          turf: {
            totalDue: admin.firestore.FieldValue.increment(-amount),
            pendingAmount: admin.firestore.FieldValue.increment(-amount),
          },
        },
        {merge: true}
      );
    }
    batch.delete(doc.ref);
  }
  await batch.commit();
}
