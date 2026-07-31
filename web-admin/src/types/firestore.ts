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
  result: MatchResult | null;
  turfHoursPlayed: number | null;
  turfCostTotal: number | null;
  createdAt: Timestamp;
  createdBy: string;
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
