import type { Delivery, DismissalType } from "../../types/firestore";
import { isLegalDelivery } from "./replayEngine";

/**
 * TypeScript port of mobile's ScorecardCalculator (mobile/lib/features/
 * scoreboard/domain/scorecard_calculator.dart) — same batting-order-of-
 * appearance / bowling-order-of-appearance derivation, same "byes/leg
 * byes don't count against the bowler" rule.
 */

export interface BattingEntry {
  playerId: string;
  runs: number;
  ballsFaced: number;
  fours: number;
  sixes: number;
  isOut: boolean;
  dismissalType: DismissalType | null;
  dismissalBowlerId: string | null;
  dismissalFielderId: string | null;
}

export interface BowlingEntry {
  playerId: string;
  ballsBowled: number;
  runsConceded: number;
  wickets: number;
}

export interface FallOfWicket {
  wicketNumber: number;
  teamRunsAtFall: number;
  playerOutId: string;
  overNumber: number;
  ballInOverSeq: number;
}

export function battingScorecard(deliveries: Delivery[]): BattingEntry[] {
  const order: string[] = [];
  const runs = new Map<string, number>();
  const ballsFaced = new Map<string, number>();
  const fours = new Map<string, number>();
  const sixes = new Map<string, number>();
  const dismissals = new Map<string, Delivery>();

  const ensureSeen = (playerId: string) => {
    if (!order.includes(playerId)) order.push(playerId);
  };

  for (const d of deliveries) {
    ensureSeen(d.strikerId);
    ensureSeen(d.nonStrikerId);

    if (d.isLegalDelivery) {
      ballsFaced.set(d.strikerId, (ballsFaced.get(d.strikerId) ?? 0) + 1);
      runs.set(d.strikerId, (runs.get(d.strikerId) ?? 0) + d.runsOffBat);
      if (d.runsOffBat === 4) fours.set(d.strikerId, (fours.get(d.strikerId) ?? 0) + 1);
      if (d.runsOffBat === 6) sixes.set(d.strikerId, (sixes.get(d.strikerId) ?? 0) + 1);
    }

    if (d.dismissal) {
      dismissals.set(d.dismissal.playerOutId, d);
    }
  }

  return order.map((playerId) => {
    const dismissalBall = dismissals.get(playerId);
    return {
      playerId,
      runs: runs.get(playerId) ?? 0,
      ballsFaced: ballsFaced.get(playerId) ?? 0,
      fours: fours.get(playerId) ?? 0,
      sixes: sixes.get(playerId) ?? 0,
      isOut: dismissalBall != null,
      dismissalType: dismissalBall?.dismissal?.type ?? null,
      dismissalBowlerId: dismissalBall?.bowlerId ?? null,
      dismissalFielderId: dismissalBall?.dismissal?.fielderId ?? null,
    };
  });
}

export function bowlingFigures(deliveries: Delivery[]): BowlingEntry[] {
  const order: string[] = [];
  const ballsBowled = new Map<string, number>();
  const runsConceded = new Map<string, number>();
  const wickets = new Map<string, number>();

  for (const d of deliveries) {
    if (!order.includes(d.bowlerId)) order.push(d.bowlerId);

    if (d.isLegalDelivery) {
      ballsBowled.set(d.bowlerId, (ballsBowled.get(d.bowlerId) ?? 0) + 1);
    }

    if (d.outcome !== "bye" && d.outcome !== "leg_bye") {
      runsConceded.set(d.bowlerId, (runsConceded.get(d.bowlerId) ?? 0) + d.totalRuns);
    }

    if (d.dismissal && d.dismissal.type !== "run_out" && d.dismissal.type !== "retired_hurt") {
      wickets.set(d.bowlerId, (wickets.get(d.bowlerId) ?? 0) + 1);
    }
  }

  return order.map((bowlerId) => ({
    playerId: bowlerId,
    ballsBowled: ballsBowled.get(bowlerId) ?? 0,
    runsConceded: runsConceded.get(bowlerId) ?? 0,
    wickets: wickets.get(bowlerId) ?? 0,
  }));
}

export function fallOfWickets(deliveries: Delivery[]): FallOfWicket[] {
  let runs = 0;
  let wicketNumber = 0;
  const result: FallOfWicket[] = [];
  for (const d of deliveries) {
    runs += d.totalRuns;
    if (d.dismissal) {
      wicketNumber += 1;
      result.push({
        wicketNumber,
        teamRunsAtFall: runs,
        playerOutId: d.dismissal.playerOutId,
        overNumber: d.overNumber,
        ballInOverSeq: d.ballInOverSeq,
      });
    }
  }
  return result;
}

export function oversDisplay(legalBallsBowled: number): string {
  return `${Math.floor(legalBallsBowled / 6)}.${legalBallsBowled % 6}`;
}

export interface WormGraphPoint {
  over: number;
  cumulativeRuns: number;
}

/** Cumulative runs at the end of each completed over, starting at (0, 0)
 * — mirrors mobile's ScorecardCalculator.wormGraphPoints. */
export function wormGraphPoints(deliveries: Delivery[]): WormGraphPoint[] {
  const points: WormGraphPoint[] = [{ over: 0, cumulativeRuns: 0 }];
  let runs = 0;
  for (const d of deliveries) {
    runs += d.totalRuns;
    if (d.isLegalDelivery && d.ballInOverSeq === 6) {
      points.push({ over: d.overNumber + 1, cumulativeRuns: runs });
    }
  }
  return points;
}

export { isLegalDelivery };
