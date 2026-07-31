import {BallDoc, InningsSummary} from "./types";

/**
 * Recomputes the authoritative innings summary by replaying the full
 * ordered set of `balls` docs for one innings. This is a deliberate,
 * independent re-implementation of the same math as the Flutter app's
 * pure-Dart `ScoringEngine` (mobile/lib/features/live_scoring/domain/
 * scoring_engine/scoring_engine.dart) — kept in sync by shared unit-test
 * fixtures rather than shared code, so a bug in one client's arithmetic
 * can't silently become "the truth" for every other client.
 *
 * Custom rule reminder (see shared/firestore-schema.md): a `wide` awards
 * 1 extra run immediately; a `no_ball` awards ZERO runs automatically —
 * the rebowled delivery is a separate, normally-scored document. Neither
 * a `wide` nor a `no_ball` advances the over's legal ball count.
 */
export function computeInningsSummary(
  deliveries: BallDoc[],
  totalOvers: number,
  target: number | null
): InningsSummary {
  const ordered = [...deliveries].sort(
    (a, b) => a.displaySequence - b.displaySequence
  );

  let runs = 0;
  let wickets = 0;
  let legalBallsBowled = 0;
  const extras = {wides: 0, noBalls: 0, byes: 0, legByes: 0};

  for (const ball of ordered) {
    runs += ball.totalRuns;
    if (ball.isLegalDelivery) legalBallsBowled += 1;
    if (ball.dismissal) wickets += 1;

    switch (ball.outcome) {
    case "wide":
      extras.wides += ball.extraRuns;
      break;
    case "no_ball":
      // Custom rule: no automatic run recorded against the no-ball itself.
      break;
    case "bye":
      extras.byes += ball.extraRuns;
      break;
    case "leg_bye":
      extras.legByes += ball.extraRuns;
      break;
    default:
      break;
    }
  }

  const oversBowledDecimal = legalBallsBowled / 6;
  const currentRunRate = legalBallsBowled === 0 ? 0 : runs / oversBowledDecimal;

  const totalLegalBalls = totalOvers * 6;
  const ballsRemaining =
    target === null ? null : Math.max(totalLegalBalls - legalBallsBowled, 0);
  const requiredRuns = target === null ? null : target - runs;
  const requiredRunRate =
    target === null || ballsRemaining === null
      ? null
      : ballsRemaining === 0
        ? 0
        : (requiredRuns as number) / (ballsRemaining / 6);

  return {
    runs,
    wickets,
    legalBallsBowled,
    extras,
    currentRunRate,
    target,
    requiredRuns,
    requiredRunRate,
    ballsRemaining,
  };
}
