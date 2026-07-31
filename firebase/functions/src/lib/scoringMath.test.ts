import {computeInningsSummary} from "./scoringMath";
import {BallDoc} from "./types";

function ball(overrides: Partial<BallDoc>): BallDoc {
  return {
    matchId: "m1",
    inningsId: "m1_1",
    overNumber: 0,
    ballInOverSeq: 1,
    rebowlSeq: 0,
    displaySequence: 0,
    strikerId: "p1",
    nonStrikerId: "p2",
    bowlerId: "p3",
    outcome: "dot",
    runsOffBat: 0,
    extraRuns: 0,
    totalRuns: 0,
    isLegalDelivery: true,
    dismissal: null,
    recordedBy: "umpire1",
    ...overrides,
  };
}

describe("computeInningsSummary", () => {
  it("sums runs and legal balls for a simple over", () => {
    const deliveries = [
      ball({displaySequence: 0, ballInOverSeq: 1, outcome: "runs", runsOffBat: 1, totalRuns: 1}),
      ball({displaySequence: 1, ballInOverSeq: 2, outcome: "dot"}),
      ball({displaySequence: 2, ballInOverSeq: 3, outcome: "runs", runsOffBat: 4, totalRuns: 4}),
    ];
    const summary = computeInningsSummary(deliveries, 20, null);
    expect(summary.runs).toBe(5);
    expect(summary.legalBallsBowled).toBe(3);
  });

  it("does not advance the ball slot or award a run for a no-ball, and scores the rebowl normally", () => {
    const deliveries = [
      // slot (0,4) rebowlSeq 0: no-ball, zero runs (custom rule)
      ball({
        displaySequence: 0,
        ballInOverSeq: 4,
        rebowlSeq: 0,
        outcome: "no_ball",
        isLegalDelivery: false,
        totalRuns: 0,
      }),
      // slot (0,4) rebowlSeq 1: the rebowl, scored as a normal six
      ball({
        displaySequence: 1,
        ballInOverSeq: 4,
        rebowlSeq: 1,
        outcome: "runs",
        runsOffBat: 6,
        totalRuns: 6,
        isLegalDelivery: true,
      }),
    ];
    const summary = computeInningsSummary(deliveries, 20, null);
    expect(summary.runs).toBe(6); // no automatic run from the no-ball itself
    expect(summary.legalBallsBowled).toBe(1); // only the rebowl counts
    expect(summary.extras.noBalls).toBe(0);
  });

  it("credits exactly 1 extra run for a wide and does not advance the slot", () => {
    const deliveries = [
      ball({
        displaySequence: 0,
        ballInOverSeq: 4,
        rebowlSeq: 0,
        outcome: "wide",
        extraRuns: 1,
        totalRuns: 1,
        isLegalDelivery: false,
      }),
    ];
    const summary = computeInningsSummary(deliveries, 20, null);
    expect(summary.runs).toBe(1);
    expect(summary.legalBallsBowled).toBe(0);
    expect(summary.extras.wides).toBe(1);
  });

  it("computes required runs/run-rate for a second innings chase", () => {
    const deliveries = [
      ball({displaySequence: 0, ballInOverSeq: 1, outcome: "runs", runsOffBat: 2, totalRuns: 2}),
    ];
    const summary = computeInningsSummary(deliveries, 20, 150);
    expect(summary.target).toBe(150);
    expect(summary.requiredRuns).toBe(148);
    expect(summary.ballsRemaining).toBe(20 * 6 - 1);
  });

  it("handles zero balls bowled without dividing by zero", () => {
    const summary = computeInningsSummary([], 20, null);
    expect(summary.currentRunRate).toBe(0);
  });
});
