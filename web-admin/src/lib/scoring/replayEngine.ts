import type { BallOutcome, Delivery } from "../../types/firestore";

/**
 * Deliberate independent TypeScript port of the mobile app's pure-Dart
 * ScoringEngine (mobile/lib/features/live_scoring/domain/scoring_engine/
 * scoring_engine.dart) — same rotation order (runs rotate strike, then a
 * dismissal swaps in the replacement, then legal-ball-6 always rotates
 * regardless of that ball's own run parity), same deterministic slot
 * numbering, same early-completion truncation. Only what the admin
 * dashboard's ball-run-correction editor needs is ported — not the full
 * live-scoring input surface (wickets, extras, openers/bowler prompts),
 * which stays mobile-only.
 */

type EventInput = Pick<Delivery, "outcome" | "runsOffBat" | "extraRuns" | "dismissal">;
type SlotKey = Pick<Delivery, "overNumber" | "ballInOverSeq" | "rebowlSeq">;

export function isLegalDelivery(outcome: BallOutcome): boolean {
  return outcome !== "wide" && outcome !== "no_ball";
}

export function totalRunsFor(event: Pick<Delivery, "outcome" | "runsOffBat" | "extraRuns">): number {
  return event.outcome === "no_ball" ? 0 : event.runsOffBat + event.extraRuns;
}

export function deliveryDocId(inningsId: string, d: SlotKey): string {
  return `${inningsId}_${d.overNumber}_${d.ballInOverSeq}_${d.rebowlSeq}`;
}

export function overBallLabel(d: Pick<Delivery, "overNumber" | "ballInOverSeq">): string {
  return `${d.overNumber}.${d.ballInOverSeq}`;
}

class ReplayEngine {
  private deliveries: Delivery[] = [];
  private strikerId: string | null = null;
  private nonStrikerId: string | null = null;
  private currentBowlerId: string | null = null;

  private readonly totalOvers: number;
  private readonly maxWickets: number;

  constructor(totalOvers: number, maxWickets: number) {
    this.totalOvers = totalOvers;
    this.maxWickets = maxWickets;
  }

  /** Seeds already-correct recorded deliveries without re-validating or
   * re-rotating them — mirrors `scratch._deliveries.addAll(before)` in
   * the Dart engine, used only to resume from a known-good prefix. */
  seed(deliveries: Delivery[]) {
    this.deliveries = [...deliveries];
  }

  setOpeners(strikerId: string, nonStrikerId: string) {
    this.strikerId = strikerId;
    this.nonStrikerId = nonStrikerId;
  }

  setBowler(bowlerId: string) {
    this.currentBowlerId = bowlerId;
  }

  get all(): Delivery[] {
    return this.deliveries;
  }

  get isInningsComplete(): boolean {
    let wickets = 0;
    let legalBallsBowled = 0;
    for (const d of this.deliveries) {
      if (isLegalDelivery(d.outcome)) legalBallsBowled += 1;
      if (d.dismissal) wickets += 1;
    }
    return wickets >= this.maxWickets || legalBallsBowled >= this.totalOvers * 6;
  }

  private nextSlot(): SlotKey {
    if (this.deliveries.length === 0) {
      return { overNumber: 0, ballInOverSeq: 1, rebowlSeq: 0 };
    }
    const last = this.deliveries[this.deliveries.length - 1];
    if (!isLegalDelivery(last.outcome)) {
      // Wide or no-ball: same slot re-bowled.
      return {
        overNumber: last.overNumber,
        ballInOverSeq: last.ballInOverSeq,
        rebowlSeq: last.rebowlSeq + 1,
      };
    }
    if (last.ballInOverSeq >= 6) {
      return { overNumber: last.overNumber + 1, ballInOverSeq: 1, rebowlSeq: 0 };
    }
    return {
      overNumber: last.overNumber,
      ballInOverSeq: last.ballInOverSeq + 1,
      rebowlSeq: 0,
    };
  }

  private swapStrike() {
    const tmp = this.strikerId;
    this.strikerId = this.nonStrikerId;
    this.nonStrikerId = tmp;
  }

  private applyRotation(d: Delivery) {
    const rotatingRuns =
      d.outcome === "bye" || d.outcome === "leg_bye"
        ? d.extraRuns
        : d.outcome === "wide" || d.outcome === "no_ball"
          ? 0
          : d.runsOffBat;
    if (rotatingRuns % 2 === 1) this.swapStrike();

    const dismissal = d.dismissal;
    if (dismissal) {
      if (dismissal.playerOutId === this.strikerId) {
        this.strikerId = dismissal.newBatsmanId;
      } else if (dismissal.playerOutId === this.nonStrikerId) {
        this.nonStrikerId = dismissal.newBatsmanId;
      }
    }

    if (isLegalDelivery(d.outcome) && d.ballInOverSeq === 6) {
      this.swapStrike();
    }
  }

  /** Applies one event, assigning a fresh slot + the engine's current
   * striker/non-striker/bowler — mirrors ScoringEngine.applyDelivery. */
  applyEvent(event: EventInput): Delivery {
    if (this.isInningsComplete) {
      throw new Error("Cannot record a delivery — this innings has already ended.");
    }
    if (this.strikerId == null || this.nonStrikerId == null) {
      throw new Error("Openers must be set before scoring begins.");
    }
    if (this.currentBowlerId == null) {
      throw new Error("A bowler must be set before this over can start.");
    }

    const slot = this.nextSlot();
    const delivery: Delivery = {
      id: "",
      matchId: "",
      inningsId: "",
      recordedBy: "",
      ...slot,
      displaySequence: this.deliveries.length,
      strikerId: this.strikerId,
      nonStrikerId: this.nonStrikerId,
      bowlerId: this.currentBowlerId,
      outcome: event.outcome,
      runsOffBat: event.runsOffBat,
      extraRuns: event.extraRuns,
      totalRuns: totalRunsFor(event),
      isLegalDelivery: isLegalDelivery(event.outcome),
      dismissal: event.dismissal,
    };
    this.deliveries.push(delivery);
    this.applyRotation(delivery);

    if (delivery.isLegalDelivery && delivery.ballInOverSeq === 6) {
      this.currentBowlerId = null;
    }
    return delivery;
  }
}

/**
 * Corrects a normal (dot/runs) delivery's run count and re-simulates
 * everything after it, so strike rotation, later wicket placements, and
 * (if the corrected chase finishes early) trailing deliveries that
 * should never have been bowled are all handled exactly like the mobile
 * admin ball-editor — see ScoringEngine.replayWithCorrectedRuns. The
 * edited ball's own recorded striker/non-striker/bowler is trusted
 * directly (it was captured live when originally bowled) rather than
 * re-derived, which sidesteps having to special-case an edit landing
 * exactly on an over boundary.
 *
 * `deliveries` must already be ordered by displaySequence. Throws if the
 * target delivery doesn't exist or isn't a dot/runs ball. Returns the
 * full corrected list — callers persist whichever entries differ from
 * (or are absent from) what's currently stored; every kept delivery's
 * identity fields (overNumber/ballInOverSeq/rebowlSeq) are unchanged, so
 * this is always an overwrite of existing docs, never a doc-id change.
 */
export function replayWithCorrectedRuns(
  deliveries: Delivery[],
  options: { totalOvers: number; maxWickets: number },
  edit: SlotKey & { newRuns: number },
): Delivery[] {
  const editIndex = deliveries.findIndex(
    (d) =>
      d.overNumber === edit.overNumber &&
      d.ballInOverSeq === edit.ballInOverSeq &&
      d.rebowlSeq === edit.rebowlSeq,
  );
  if (editIndex === -1) {
    throw new Error("That delivery was not found.");
  }
  const target = deliveries[editIndex];
  if (target.outcome !== "dot" && target.outcome !== "runs") {
    throw new Error(
      "Only a normal delivery's runs can be edited this way — not a wide, no-ball, bye, leg bye, or wicket.",
    );
  }

  const before = deliveries.slice(0, editIndex);
  const after = deliveries.slice(editIndex);

  const scratch = new ReplayEngine(options.totalOvers, options.maxWickets);
  scratch.seed(before);
  scratch.setOpeners(target.strikerId, target.nonStrikerId);
  scratch.setBowler(target.bowlerId);

  for (let i = 0; i < after.length; i++) {
    if (scratch.isInningsComplete) break;
    const source = after[i];
    // Always outcome "runs" for the corrected ball, matching
    // BallEvent.runs(newRuns) in the Dart engine — even when newRuns is
    // 0, this is NOT relabeled "dot" (the math is identical either way;
    // only the stored outcome label would differ, and faithfulness to
    // the original engine matters more than that cosmetic choice).
    const event: EventInput =
      i === 0
        ? { outcome: "runs", runsOffBat: edit.newRuns, extraRuns: 0, dismissal: null }
        : {
            outcome: source.outcome,
            runsOffBat: source.runsOffBat,
            extraRuns: source.extraRuns,
            dismissal: source.dismissal,
          };
    scratch.applyEvent(event);
  }
  return scratch.all;
}
