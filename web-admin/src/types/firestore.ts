import type { Timestamp } from "firebase/firestore";

// Hand-mirrored from shared/firestore-schema.md — the canonical doc all
// three codebases (Dart, this file, firebase/functions) keep in sync
// against by hand. No shared codegen (see that doc's header for why).

export type AppRole = "admin" | "umpire" | "player";

export interface PlayerStats {
  totalMatches: number;
  matchesWon: number;
  matchesLost: number;
  runs: number;
  ballsFaced: number;
  strikeRate: number;
  fours: number;
  sixes: number;
  ducks: number;
  timesOut: number;
  average: number;
  highestScore: number;
  wickets: number;
  ballsBowled: number;
  runsConceded: number;
  economy: number;
  catches: number;
  runOuts: number;
  playerOfMatchCount: number;
}

export interface PlayerTurf {
  totalDue: number;
  totalPaid: number;
  pendingAmount: number;
}

export interface Player {
  id: string;
  name: string;
  nickname: string;
  mobileNumber: string;
  photoUrl: string | null;
  role: AppRole;
  isActive: boolean;
  stats: PlayerStats;
  turf: PlayerTurf;
}

export interface Team {
  id: string;
  matchId: string;
  name: string;
  side: "A" | "B";
  playerIds: string[];
  captainId: string;
  viceCaptainId: string;
  wicketKeeperId: string;
}

export type MatchStatus =
  | "scheduled"
  | "toss_pending"
  | "live"
  | "innings_break"
  | "paused"
  | "completed"
  | "abandoned";

export interface MatchResult {
  winnerTeamId: string | null;
  margin: string;
  playerOfMatchId: string | null;
}

export interface Match {
  id: string;
  name: string;
  date: Timestamp;
  venue: string;
  turfId: string;
  overs: number;
  teamAId: string;
  teamBId: string;
  playerIds: string[];
  umpireId: string;
  status: MatchStatus;
  toss: { winnerTeamId: string; decision: "bat" | "bowl" } | null;
  battingFirstTeamId: string | null;
  currentInningsNo: 1 | 2 | null;
  /** Set once, the first time the match goes `live` (recordToss) — the
   * clock useLiveScoring checks elapsed time against to auto-pause a
   * match that's run long, and resets on every admin restart so a
   * restarted match gets a fresh hour rather than pausing again
   * immediately. */
  liveStartedAt: Timestamp | null;
  result: MatchResult | null;
  turfHoursPlayed: number | null;
  turfCostTotal: number | null;
  createdAt: Timestamp;
  createdBy: string;
}

export interface InningsExtras {
  wides: number;
  noBalls: number;
  byes: number;
  legByes: number;
}

export interface InningsSummary {
  id: string;
  matchId: string;
  inningsNo: 1 | 2;
  battingTeamId: string;
  bowlingTeamId: string;
  runs: number;
  wickets: number;
  legalBallsBowled: number;
  extras: InningsExtras;
  currentRunRate: number;
  status: "in_progress" | "completed";
  target: number | null;
  requiredRuns: number | null;
  requiredRunRate: number | null;
  ballsRemaining: number | null;
}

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

/** `balls/{ballId}` — one recorded delivery. See mobile's BallMapper for
 * the canonical wire format this mirrors. */
export interface Delivery {
  id: string;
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

/** `matches/{matchId}/umpireLog/{logId}` — append-only audit trail, see
 * mobile's MatchRemoteDatasource.transferUmpire doc comment. */
export interface UmpireLogEntry {
  id: string;
  umpireId: string;
  assignedBy: string;
  action: "initial" | "transfer";
  assignedAt: Timestamp | null;
}

export interface TurfVenue {
  id: string;
  name: string;
  address: string | null;
  ratePerHour: number;
}

export interface Payment {
  id: string;
  playerId: string;
  matchId: string;
  turfId: string;
  amount: number;
  status: "pending" | "paid";
  createdAt: Timestamp;
  paidAt: Timestamp | null;
  markedPaidBy: string | null;
}

export interface BetParticipant {
  playerId: string;
  teamPicked: "A" | "B";
}

export interface BetPlayerStatus {
  playerId: string;
  direction: "receive" | "pay";
  amount: number;
  status: "pending" | "paid";
}

export interface BetSettlement {
  winningTeamId: string;
  winners: string[];
  losers: string[];
  payoutPerWinner: number;
  payoutPerLoser: number;
  perPlayerStatus: BetPlayerStatus[];
}

export interface Bet {
  id: string;
  matchId: string;
  amountPerPlayer: number;
  participants: BetParticipant[];
  participantIds: string[];
  status: "open" | "settled";
  settlement: BetSettlement | null;
  createdAt: Timestamp;
  createdBy: string;
}

export interface LeaderboardEntry {
  playerId: string;
  value: number;
}

/** `notifications/{notificationId}` — Cloud-Functions-only writes. See
 * mobile's AppNotification entity, which this mirrors. */
export interface AppNotification {
  id: string;
  type: string;
  title: string;
  body: string;
  matchId: string | null;
  createdAt: Timestamp;
  targetPlayerIds: string[] | null;
  data: Record<string, unknown>;
}

export interface StatisticsSnapshot {
  period: "overall" | "yearly" | "monthly" | "weekly";
  periodKey: string;
  mostRuns: LeaderboardEntry[];
  mostWickets: LeaderboardEntry[];
  mostSixes: LeaderboardEntry[];
  mostFours: LeaderboardEntry[];
  mostWins: LeaderboardEntry[];
  mostMvp: LeaderboardEntry[];
  bestStrikeRate?: LeaderboardEntry[];
  bestEconomy?: LeaderboardEntry[];
  highestAverage?: LeaderboardEntry[];
  mostTurfPaid?: LeaderboardEntry[];
  pendingTurfAmount?: LeaderboardEntry[];
  orangeCap?: { playerId: string; runs: number } | null;
  purpleCap?: { playerId: string; wickets: number } | null;
  highestTeamScore?: { matchId: string; teamId: string; runs: number };
  lowestTeamScore?: { matchId: string; teamId: string; runs: number };
  highestSuccessfulChase?: { matchId: string; runs: number };
  bestBowlingFigures?: {
    matchId: string;
    playerId: string;
    wickets: number;
    runs: number;
  };
  turfPaidTotal?: number;
  turfPendingTotal?: number;
}
