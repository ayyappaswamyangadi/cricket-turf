import type { Delivery } from "../../types/firestore";
import { oversDisplay } from "./scorecardCalculator";
import type { ReplayEngine } from "./replayEngine";

/**
 * Live-scoring status-bar metrics for one innings — TypeScript port of
 * the handful of arithmetic getters on mobile's InningsState
 * (mobile/lib/features/live_scoring/domain/scoring_engine/models/
 * innings_state.dart) that `scorecardCalculator.ts` doesn't already
 * cover (that file's `oversDisplay` is reused directly below).
 */
export interface LiveInningsStatus {
  runs: number;
  wickets: number;
  legalBallsBowled: number;
  overDisplay: string;
  currentRunRate: number;
  target: number | null;
  requiredRuns: number | null;
  ballsRemaining: number | null;
  requiredRunRate: number | null;
  wicketsRemaining: number;
  isInningsComplete: boolean;
  strikerId: string | null;
  nonStrikerId: string | null;
  bowlerId: string | null;
}

export function liveInningsStatus(
  engine: ReplayEngine,
  options: { totalOvers: number; maxWickets: number; target: number | null },
): LiveInningsStatus {
  const deliveries: Delivery[] = engine.all;
  const runs = deliveries.reduce((sum, d) => sum + d.totalRuns, 0);
  const wickets = deliveries.filter((d) => d.dismissal != null).length;
  const legalBallsBowled = deliveries.filter((d) => d.isLegalDelivery).length;
  const totalLegalBalls = options.totalOvers * 6;

  const currentRunRate = legalBallsBowled === 0 ? 0 : runs / (legalBallsBowled / 6);

  const target = options.target;
  const requiredRuns = target == null ? null : target - runs;
  const ballsRemaining =
    target == null ? null : Math.min(Math.max(totalLegalBalls - legalBallsBowled, 0), totalLegalBalls);

  let requiredRunRate: number | null = null;
  if (target != null && requiredRuns != null) {
    if (requiredRuns <= 0) {
      requiredRunRate = 0;
    } else if (ballsRemaining === 0) {
      requiredRunRate = 0;
    } else {
      requiredRunRate = requiredRuns / (ballsRemaining! / 6);
    }
  }

  return {
    runs,
    wickets,
    legalBallsBowled,
    overDisplay: oversDisplay(legalBallsBowled),
    currentRunRate,
    target,
    requiredRuns,
    ballsRemaining,
    requiredRunRate,
    wicketsRemaining: Math.min(Math.max(options.maxWickets - wickets, 0), options.maxWickets),
    isInningsComplete: engine.isInningsComplete,
    strikerId: engine.currentStrikerId,
    nonStrikerId: engine.currentNonStrikerId,
    bowlerId: engine.bowlerId,
  };
}
