import type { Match, MatchStatus } from "../types/firestore";

// Mirrors mobile's Match entity getters and MatchStatus.label.

export function isUpcoming(match: Match): boolean {
  return match.status === "scheduled" || match.status === "toss_pending";
}

export function isLive(match: Match): boolean {
  return match.status === "live" || match.status === "innings_break";
}

// Paused isn't "live" (scoring is blocked until an admin restarts it), but
// it isn't upcoming or completed either — an ongoing-match view (e.g. the
// player home screen's "Live" section) should still surface it rather than
// burying it under "past".
export function isPaused(match: Match): boolean {
  return match.status === "paused";
}

export function isCompleted(match: Match): boolean {
  return match.status === "completed";
}

export const matchStatusLabel: Record<MatchStatus, string> = {
  scheduled: "Scheduled",
  toss_pending: "Toss pending",
  live: "Live",
  innings_break: "Innings break",
  paused: "Paused",
  completed: "Completed",
  abandoned: "Abandoned",
};
