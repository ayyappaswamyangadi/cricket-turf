import { useEffect, useMemo, useRef, useState } from "react";
import { doc, serverTimestamp, setDoc, updateDoc } from "firebase/firestore";
import { db } from "../firebase";
import { useAuth } from "./useAuth";
import { useMatchWithTeams } from "./useMatchWithTeams";
import { useInningsSummary } from "./useInningsSummary";
import { useBalls } from "./useBalls";
import { useTransferUmpire } from "./useTransferUmpire";
import { ReplayEngine, deliveryDocId, type EventInput } from "../lib/scoring/replayEngine";
import { liveInningsStatus, type LiveInningsStatus } from "../lib/scoring/inningsState";

export interface OverCompleted {
  overNumber: number;
  runs: number;
  wickets: number;
  bowlerId: string;
}

const PAUSE_AFTER_MS = 60 * 60 * 1000;
const ELAPSED_CHECK_INTERVAL_MS = 30 * 1000;

/**
 * Web port of mobile's LiveScoringController + LiveScoringRemoteDatasource
 * (mobile/lib/features/live_scoring/presentation/providers/
 * live_scoring_controller.dart) — same single-write-authority design
 * (firestore.rules only lets the assigned umpire/admin write `balls`/
 * `innings` for this match, so there's no concurrent-writer scenario),
 * same "derive state by replaying the ordered `balls` log" approach via
 * ReplayEngine.replay. The one thing that can't be derived purely from
 * already-recorded deliveries is a striker/non-striker/bowler pick made
 * *before* the first ball that reflects it exists yet — mirrored here by
 * layering `pendingOpeners`/`pendingBowlerId` local state on top of the
 * replayed engine, cleared as soon as a new delivery lands (deliveries
 * grow), same as the local in-memory engine on mobile only becoming
 * "durable" once the next ball is recorded.
 */
export function useLiveScoring(matchId: string | undefined) {
  const { user } = useAuth();
  const { match, teamA, teamB, loading: matchLoading } = useMatchWithTeams(matchId);
  const transferUmpire = useTransferUmpire();

  const m = match.data;
  const inningsNo = m?.currentInningsNo ?? 1;
  const inningsId = matchId ? `${matchId}_${inningsNo}` : null;
  const totalOvers = m?.overs ?? 0;

  const battingTeamId =
    m == null
      ? null
      : inningsNo === 1
        ? m.battingFirstTeamId
        : m.battingFirstTeamId === m.teamAId
          ? m.teamBId
          : m.teamAId;
  const bowlingTeamId =
    m == null || battingTeamId == null ? null : battingTeamId === m.teamAId ? m.teamBId : m.teamAId;

  const battingTeam = battingTeamId === teamA.data?.id ? teamA.data : battingTeamId === teamB.data?.id ? teamB.data : null;
  const bowlingTeam = bowlingTeamId === teamA.data?.id ? teamA.data : bowlingTeamId === teamB.data?.id ? teamB.data : null;

  // Squad size - 1 (not a hardcoded 10), so turf sides with fewer than 11
  // players still end their innings at the right wicket — mirrors
  // LiveScoringController.build's maxWickets computation.
  const squadSize = battingTeam?.playerIds.length ?? 11;
  const maxWickets = squadSize > 1 ? squadSize - 1 : 1;

  const inningsSummary = useInningsSummary(inningsId);
  const { data: deliveries, loading: deliveriesLoading } = useBalls(inningsId);

  // Innings-1's doc is created lazily the first time this page loads,
  // same as LiveScoringController.build — recordToss only flips the
  // match to `live`, nothing analogous ever runs for innings 1 otherwise.
  const creatingInnings1 = useRef(false);
  useEffect(() => {
    if (!matchId || !inningsId || inningsNo !== 1) return;
    if (inningsSummary.loading || inningsSummary.data != null) return;
    if (creatingInnings1.current || !battingTeamId || !bowlingTeamId) return;
    creatingInnings1.current = true;
    createInnings(matchId, 1, battingTeamId, bowlingTeamId, null).catch(() => {
      creatingInnings1.current = false;
    });
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [matchId, inningsId, inningsNo, inningsSummary.loading, inningsSummary.data, battingTeamId, bowlingTeamId]);

  const [pendingOpeners, setPendingOpeners] = useState<{ strikerId: string; nonStrikerId: string } | null>(
    null,
  );
  const [pendingBowlerId, setPendingBowlerId] = useState<string | null>(null);
  const resetKeyRef = useRef<string>("");
  useEffect(() => {
    const key = `${inningsId ?? ""}:${deliveries.length}`;
    if (resetKeyRef.current !== "" && resetKeyRef.current !== key) {
      setPendingOpeners(null);
      setPendingBowlerId(null);
    }
    resetKeyRef.current = key;
  }, [inningsId, deliveries.length]);

  // Auto-pause a match that's been live for over an hour — whichever
  // client (umpire's or admin's) currently has this screen open is the
  // one that writes the transition; firestore.rules then blocks anyone
  // but an admin from writing `status` back away from `paused` (see
  // useRestartMatch), so the umpire genuinely can't self-resume. Setting
  // `status: "paused"` more than once is harmless (idempotent), so no
  // extra guard is needed against this firing again before the snapshot
  // listener has caught up.
  useEffect(() => {
    if (!matchId || !m || m.status !== "live" || !m.liveStartedAt) return;
    const startedAtMs = m.liveStartedAt.toMillis();
    const check = () => {
      if (Date.now() - startedAtMs >= PAUSE_AFTER_MS) {
        updateDoc(doc(db, "matches", matchId), { status: "paused" }).catch(() => {});
      }
    };
    check();
    const interval = setInterval(check, ELAPSED_CHECK_INTERVAL_MS);
    return () => clearInterval(interval);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [matchId, m?.status, m?.liveStartedAt]);

  const target = inningsSummary.data?.target ?? null;
  const engine = useMemo(() => {
    const e = ReplayEngine.replay(deliveries, totalOvers || 1, maxWickets, target);
    if (pendingOpeners) e.setOpeners(pendingOpeners.strikerId, pendingOpeners.nonStrikerId);
    if (pendingBowlerId) e.setBowler(pendingBowlerId);
    return e;
  }, [deliveries, totalOvers, maxWickets, target, pendingOpeners, pendingBowlerId]);

  const status: LiveInningsStatus = useMemo(
    () => liveInningsStatus(engine, { totalOvers: totalOvers || 1, maxWickets, target }),
    [engine, totalOvers, maxWickets, target],
  );

  const needsOpeners = status.strikerId == null || status.nonStrikerId == null;
  const needsNewBowler = !needsOpeners && !status.isInningsComplete && status.bowlerId == null;

  async function setOpeners(strikerId: string, nonStrikerId: string) {
    if (!matchId || !m) return;
    if (!m.umpireId) {
      if (!user) throw new Error("Not signed in.");
      await transferUmpire(matchId, user.uid, user.uid, true);
    }
    setPendingOpeners({ strikerId, nonStrikerId });
    if (inningsId) {
      await writeLiveParticipants(inningsId, {
        strikerId,
        nonStrikerId,
        bowlerId: status.bowlerId,
      });
    }
  }

  async function setBowler(bowlerId: string) {
    if (!matchId || !inningsId) return;
    setPendingBowlerId(bowlerId);
    await writeLiveParticipants(inningsId, {
      strikerId: status.strikerId,
      nonStrikerId: status.nonStrikerId,
      bowlerId,
    });
    // First ball of a fresh innings (1 or 2): flip the match back/into
    // `live` — matches setBowler's auto-resume-to-live on mobile.
    if (status.legalBallsBowled === 0) {
      await updateDoc(doc(db, "matches", matchId), { status: "live" });
    }
  }

  function substituteBatsman(outgoingId: string, incomingId: string) {
    if (!inningsId) return Promise.resolve();
    let strikerId = status.strikerId;
    let nonStrikerId = status.nonStrikerId;
    if (strikerId === outgoingId) strikerId = incomingId;
    else if (nonStrikerId === outgoingId) nonStrikerId = incomingId;
    else throw new Error("Only the two batsmen currently at the crease can be substituted.");
    setPendingOpeners({ strikerId: strikerId!, nonStrikerId: nonStrikerId! });
    return writeLiveParticipants(inningsId, { strikerId, nonStrikerId, bowlerId: status.bowlerId });
  }

  async function recordOutcome(
    event: EventInput,
  ): Promise<{ overCompleted: OverCompleted | null; inningsCompleted: boolean }> {
    if (!matchId || !inningsId) throw new Error("Not ready.");
    if (m?.status === "paused") {
      throw new Error("This match is paused after running over an hour. Ask your admin to restart the match.");
    }
    const delivery = engine.applyEvent(event);
    const id = deliveryDocId(inningsId, delivery);
    await setDoc(doc(db, "balls", id), {
      matchId,
      inningsId,
      overNumber: delivery.overNumber,
      ballInOverSeq: delivery.ballInOverSeq,
      rebowlSeq: delivery.rebowlSeq,
      displaySequence: delivery.displaySequence,
      strikerId: delivery.strikerId,
      nonStrikerId: delivery.nonStrikerId,
      bowlerId: delivery.bowlerId,
      outcome: delivery.outcome,
      runsOffBat: delivery.runsOffBat,
      extraRuns: delivery.extraRuns,
      totalRuns: delivery.totalRuns,
      isLegalDelivery: delivery.isLegalDelivery,
      dismissal: delivery.dismissal,
      recordedBy: user?.uid ?? "web-admin",
      timestamp: serverTimestamp(),
    });

    let overCompleted: OverCompleted | null = null;
    if (delivery.isLegalDelivery && delivery.ballInOverSeq === 6) {
      const overBalls = engine.all.filter((d) => d.overNumber === delivery.overNumber);
      overCompleted = {
        overNumber: delivery.overNumber,
        runs: overBalls.reduce((sum, d) => sum + d.totalRuns, 0),
        wickets: overBalls.filter((d) => d.dismissal != null).length,
        bowlerId: delivery.bowlerId,
      };
    }
    return { overCompleted, inningsCompleted: engine.isInningsComplete };
  }

  async function endInnings(turfHoursPlayed?: number) {
    if (!matchId || !inningsId || !m) return;
    await completeInnings(inningsId);
    if (inningsNo === 1) {
      const newBattingTeamId = m.battingFirstTeamId === m.teamAId ? m.teamBId : m.teamAId;
      const newBowlingTeamId = m.battingFirstTeamId!;
      await createInnings(matchId, 2, newBattingTeamId, newBowlingTeamId, status.runs + 1);
      await updateDoc(doc(db, "matches", matchId), { currentInningsNo: 2, status: "innings_break" });
    } else {
      await completeMatch(matchId, turfHoursPlayed);
    }
  }

  async function endMatch(turfHoursPlayed?: number) {
    if (!matchId) return;
    await completeMatch(matchId, turfHoursPlayed);
  }

  const loading = matchLoading || deliveriesLoading || (inningsNo === 1 && inningsSummary.loading);

  return {
    loading,
    match: m,
    teamA: teamA.data,
    teamB: teamB.data,
    inningsId,
    inningsNo,
    totalOvers,
    maxWickets,
    battingPlayerIds: battingTeam?.playerIds ?? [],
    bowlingPlayerIds: bowlingTeam?.playerIds ?? [],
    battingTeamName: battingTeam?.name,
    bowlingTeamName: bowlingTeam?.name,
    status,
    isPaused: m?.status === "paused",
    needsOpeners,
    needsNewBowler,
    deliveries,
    actions: {
      setOpeners,
      setBowler,
      substituteBatsman,
      recordOutcome,
      endInnings,
      endMatch,
    },
  };
}

async function createInnings(
  matchId: string,
  inningsNo: 1 | 2,
  battingTeamId: string,
  bowlingTeamId: string,
  target: number | null,
) {
  await setDoc(doc(db, "innings", `${matchId}_${inningsNo}`), {
    matchId,
    inningsNo,
    battingTeamId,
    bowlingTeamId,
    runs: 0,
    wickets: 0,
    legalBallsBowled: 0,
    extras: { wides: 0, noBalls: 0, byes: 0, legByes: 0 },
    currentRunRate: 0,
    target,
    requiredRuns: target,
    requiredRunRate: null,
    ballsRemaining: null,
    currentBatsmen: { strikerId: null, nonStrikerId: null },
    currentBowlerId: null,
    status: "in_progress",
    completedAt: null,
  });
}

async function completeInnings(inningsId: string) {
  await setDoc(
    doc(db, "innings", inningsId),
    { status: "completed", completedAt: serverTimestamp() },
    { merge: true },
  );
}

async function completeMatch(matchId: string, turfHoursPlayed: number | undefined) {
  const update: Record<string, unknown> = { status: "completed" };
  if (turfHoursPlayed != null) update.turfHoursPlayed = turfHoursPlayed;
  await updateDoc(doc(db, "matches", matchId), update);
}

/** Always writes the full striker/non-striker/bowler triple together
 * (rather than a partial patch) so this never depends on exactly how
 * Firestore's nested-map merge behaves — purely a cross-device display
 * convenience (scoreboard), never the write-side source of truth, which
 * always comes from replaying `balls` via ReplayEngine.replay. */
async function writeLiveParticipants(
  inningsId: string,
  participants: { strikerId: string | null; nonStrikerId: string | null; bowlerId: string | null },
) {
  await setDoc(
    doc(db, "innings", inningsId),
    {
      currentBatsmen: {
        strikerId: participants.strikerId,
        nonStrikerId: participants.nonStrikerId,
      },
      currentBowlerId: participants.bowlerId,
    },
    { merge: true },
  );
}
