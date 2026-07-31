// Hand-mirrored subset of shared/firestore-schema.md needed by Cloud
// Functions. Keep this in sync with that document — see its header note
// about why there's no shared codegen between Dart/TS/TS.

export type BallOutcome =
  | "dot"
  | "runs"
  | "wide"
  | "no_ball"
  | "bye"
  | "leg_bye"
  | "wicket";

export type DismissalType =
  | "bowled"
  | "caught"
  | "lbw"
  | "run_out"
  | "stumped"
  | "hit_wicket"
  | "retired_hurt";

export interface Dismissal {
  type: DismissalType;
  playerOutId: string;
  fielderId: string | null;
  newBatsmanId: string | null;
}

export interface BallDoc {
  matchId: string;
  inningsId: string;
  overNumber: number;
  ballInOverSeq: number;
  rebowlSeq: number;
  displaySequence: number;
  strikerId: string;
  nonStrikerId: string;
  bowlerId: string;
  outcome: BallOutcome;
  runsOffBat: number;
  extraRuns: number;
  totalRuns: number;
  isLegalDelivery: boolean;
  dismissal: Dismissal | null;
  recordedBy: string;
}

export interface InningsExtras {
  wides: number;
  noBalls: number;
  byes: number;
  legByes: number;
}

export interface InningsSummary {
  runs: number;
  wickets: number;
  legalBallsBowled: number;
  extras: InningsExtras;
  currentRunRate: number;
  target: number | null;
  requiredRuns: number | null;
  requiredRunRate: number | null;
  ballsRemaining: number | null;
}
