import type { Match, MatchStatus } from "../types/firestore";

// Mirrors mobile's Match entity getters and MatchStatus.label.

export function isUpcoming(match: Match): boolean {
  return match.status === "scheduled" || match.status === "toss_pending";
}

export function isLive(match: Match): boolean {
  return match.status === "live" || match.status === "innings_break";
}

export function isCompleted(match: Match): boolean {
  return match.status === "completed";
}

export const matchStatusLabel: Record<MatchStatus, string> = {
  scheduled: "Scheduled",
  toss_pending: "Toss pending",
  live: "Live",
  innings_break: "Innings break",
  completed: "Completed",
  abandoned: "Abandoned",
};
