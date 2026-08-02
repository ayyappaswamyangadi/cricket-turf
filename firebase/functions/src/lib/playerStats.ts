import * as admin from "firebase-admin";

import {BallDoc} from "./types";

interface MatchDoc {
  playerIds: string[];
  teamAId: string;
  teamBId: string;
  date: admin.firestore.Timestamp;
  result: {winnerTeamId: string | null; playerOfMatchId: string | null} | null;
}

interface TeamDoc {
  playerIds: string[];
}

export interface PlayerMatchDelta {
  totalMatches: number;
  matchesWon: number;
  matchesLost: number;
  runs: number;
  ballsFaced: number;
  fours: number;
  sixes: number;
  ducks: number;
  matchRuns: number; // used to update highestScore, not written directly
  timesOut: number; // dismissals (excl. retired hurt) — denominator for batting average
  wickets: number;
  ballsBowled: number;
  runsConceded: number;
  catches: number;
  runOuts: number;
  playerOfMatchCount: number;
}

function emptyDelta(): PlayerMatchDelta {
  return {
    totalMatches: 0,
    matchesWon: 0,
    matchesLost: 0,
    runs: 0,
    ballsFaced: 0,
    fours: 0,
    sixes: 0,
    ducks: 0,
    matchRuns: 0,
    timesOut: 0,
    wickets: 0,
    ballsBowled: 0,
    runsConceded: 0,
    catches: 0,
    runOuts: 0,
    playerOfMatchCount: 0,
  };
}

/**
 * Derives each player's stat deltas for one completed match from its full
 * ball-by-ball record. Pure computation, no writes — shared by
 * [applyPlayerMatchStats] (adds these, once, at match completion) and
 * `deleteMatch`'s reversal path (subtracts these exact same numbers when
 * an admin deletes a completed match, so nothing about a removed match
 * lingers in anyone's career stats).
 *
 * Note on "balls faced": a `no_ball` delivery itself is not counted as
 * faced (it carries zero runs/credit per the custom rule) — only the
 * rebowled, normally-scored delivery that follows it counts. This mirrors
 * how `isLegalDelivery` already drives over-completion in the scoring
 * engine, so "faced" and "legal" are the same predicate here.
 */
export async function computePlayerMatchDeltas(
  db: admin.firestore.Firestore,
  match: MatchDoc,
  deliveries: BallDoc[]
): Promise<Map<string, PlayerMatchDelta>> {
  const [teamASnap, teamBSnap] = await Promise.all([
    db.collection("teams").doc(match.teamAId).get(),
    db.collection("teams").doc(match.teamBId).get(),
  ]);
  const teamAPlayerIds = new Set(
    (teamASnap.data() as TeamDoc | undefined)?.playerIds ?? []
  );
  const teamBPlayerIds = new Set(
    (teamBSnap.data() as TeamDoc | undefined)?.playerIds ?? []
  );

  const deltas = new Map<string, PlayerMatchDelta>();
  const getDelta = (playerId: string): PlayerMatchDelta => {
    let d = deltas.get(playerId);
    if (!d) {
      d = emptyDelta();
      deltas.set(playerId, d);
    }
    return d;
  };

  for (const playerId of match.playerIds) {
    const delta = getDelta(playerId);
    delta.totalMatches = 1;
    if (match.result?.winnerTeamId) {
      const onWinningTeam =
        (teamAPlayerIds.has(playerId) &&
          match.result.winnerTeamId === match.teamAId) ||
        (teamBPlayerIds.has(playerId) &&
          match.result.winnerTeamId === match.teamBId);
      if (onWinningTeam) delta.matchesWon = 1;
      else delta.matchesLost = 1;
    }
  }

  for (const ball of deliveries) {
    const striker = getDelta(ball.strikerId);
    if (ball.isLegalDelivery) {
      striker.ballsFaced += 1;
      striker.runs += ball.runsOffBat;
      striker.matchRuns += ball.runsOffBat;
      if (ball.runsOffBat === 4) striker.fours += 1;
      if (ball.runsOffBat === 6) striker.sixes += 1;

      const bowler = getDelta(ball.bowlerId);
      bowler.ballsBowled += 1;
      bowler.runsConceded += ball.totalRuns;
    }

    if (ball.dismissal) {
      const {type, fielderId} = ball.dismissal;
      if (type !== "run_out" && type !== "retired_hurt") {
        getDelta(ball.bowlerId).wickets += 1;
      }
      if (type === "caught" && fielderId) {
        getDelta(fielderId).catches += 1;
      }
      if (type === "run_out" && fielderId) {
        getDelta(fielderId).runOuts += 1;
      }
    }
  }

  // Ducks/timesOut: dismissed at all (retirement doesn't count as "out"
  // for average purposes — the batter can resume in a later match, this
  // is a friend-group scoring simplification, not a Test-match rule).
  for (const [playerId, delta] of deltas) {
    const wasDismissed = deliveries.some(
      (b) =>
        b.dismissal?.playerOutId === playerId &&
        b.dismissal.type !== "retired_hurt"
    );
    if (wasDismissed) {
      delta.timesOut = 1;
      if (delta.matchRuns === 0) delta.ducks = 1;
    }
  }

  if (match.result?.playerOfMatchId) {
    getDelta(match.result.playerOfMatchId).playerOfMatchCount = 1;
  }

  return deltas;
}

/**
 * Applies deltas from [computePlayerMatchDeltas] to `players/{id}.stats`
 * as atomic increments (never overwrites — safe even if this ever ran
 * twice, since `matches/{id}.status` only transitions to 'completed'
 * once), plus a `matchPlayerStats/{matchId}_{playerId}` per-match
 * snapshot per player (queried by statistics.ts for period leaderboards,
 * and by `deleteMatch` to know exactly what to reverse later).
 */
export async function applyPlayerMatchStats(
  db: admin.firestore.Firestore,
  matchId: string,
  match: MatchDoc,
  deliveries: BallDoc[]
): Promise<void> {
  const deltas = await computePlayerMatchDeltas(db, match, deliveries);

  const batch = db.batch();
  for (const [playerId, delta] of deltas) {
    // Per-match snapshot, queried by statistics.ts to build monthly/yearly
    // leaderboards (career totals on `players.stats` only support "overall").
    batch.set(db.collection("matchPlayerStats").doc(`${matchId}_${playerId}`), {
      matchId,
      playerId,
      matchDate: match.date,
      runs: delta.matchRuns,
      ballsFaced: delta.ballsFaced,
      fours: delta.fours,
      sixes: delta.sixes,
      wickets: delta.wickets,
      ballsBowled: delta.ballsBowled,
      runsConceded: delta.runsConceded,
      won: delta.matchesWon === 1,
      wasMvp: delta.playerOfMatchCount === 1,
      timesOut: delta.timesOut,
    });

    const ref = db.collection("players").doc(playerId);
    batch.set(
      ref,
      {
        stats: {
          totalMatches: admin.firestore.FieldValue.increment(delta.totalMatches),
          matchesWon: admin.firestore.FieldValue.increment(delta.matchesWon),
          matchesLost: admin.firestore.FieldValue.increment(delta.matchesLost),
          runs: admin.firestore.FieldValue.increment(delta.runs),
          ballsFaced: admin.firestore.FieldValue.increment(delta.ballsFaced),
          fours: admin.firestore.FieldValue.increment(delta.fours),
          sixes: admin.firestore.FieldValue.increment(delta.sixes),
          ducks: admin.firestore.FieldValue.increment(delta.ducks),
          timesOut: admin.firestore.FieldValue.increment(delta.timesOut),
          wickets: admin.firestore.FieldValue.increment(delta.wickets),
          ballsBowled: admin.firestore.FieldValue.increment(delta.ballsBowled),
          runsConceded: admin.firestore.FieldValue.increment(delta.runsConceded),
          catches: admin.firestore.FieldValue.increment(delta.catches),
          runOuts: admin.firestore.FieldValue.increment(delta.runOuts),
          playerOfMatchCount: admin.firestore.FieldValue.increment(
            delta.playerOfMatchCount
          ),
        },
      },
      {merge: true}
    );
  }
  await batch.commit();

  // Second pass: highestScore/strikeRate/economy/average need the
  // post-increment totals, so they're recomputed from a fresh read rather
  // than incremented.
  await Promise.all(
    Array.from(deltas.entries()).map(async ([playerId, delta]) => {
      const ref = db.collection("players").doc(playerId);
      const snap = await ref.get();
      const stats = snap.data()?.stats ?? {};
      const highestScore = Math.max(stats.highestScore ?? 0, delta.matchRuns);
      const strikeRate =
        stats.ballsFaced > 0 ? (stats.runs * 100) / stats.ballsFaced : 0;
      const economy =
        stats.ballsBowled > 0
          ? stats.runsConceded / (stats.ballsBowled / 6)
          : 0;
      // Never-dismissed players show average == total runs (a common
      // simplification, since a true "undefined" average doesn't sort
      // meaningfully on a leaderboard).
      const average = stats.timesOut > 0 ? stats.runs / stats.timesOut : stats.runs;
      await ref.set(
        {stats: {highestScore, strikeRate, economy, average}},
        {merge: true}
      );
    })
  );
}
