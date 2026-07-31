import * as admin from "firebase-admin";
import {HttpsError, onCall} from "firebase-functions/v2/https";

type ReportType = "monthly" | "player" | "financial" | "bet" | "turf_expense";

interface GenerateReportRequest {
  type: ReportType;
  from: string; // ISO date
  to: string; // ISO date
  playerId?: string; // required for "player" report type
}

/**
 * Admin-only: assembles report *data* (the web-admin renders it to PDF via
 * @react-pdf/renderer and to Excel via exceljs — see web-admin/src/lib/pdf
 * and web-admin/src/lib/excel, M11). This callable exists for reports that
 * need data spanning multiple players/turfs a client shouldn't be able to
 * query directly (e.g. cross-player financial totals) — everything else
 * (a single player's own stats) the client can already read per the
 * Firestore rules and doesn't need this callable.
 */
export const generateReport = onCall<GenerateReportRequest>(async (request) => {
  if (request.auth?.token.role !== "admin") {
    throw new HttpsError("permission-denied", "Only an admin can generate reports.");
  }
  const {type, from, to, playerId} = request.data;
  const db = admin.firestore();
  const fromTs = admin.firestore.Timestamp.fromDate(new Date(from));
  const toTs = admin.firestore.Timestamp.fromDate(new Date(to));

  switch (type) {
  case "financial":
  case "turf_expense": {
    const paymentsSnap = await db
      .collection("payments")
      .where("createdAt", ">=", fromTs)
      .where("createdAt", "<", toTs)
      .get();
    const rows = paymentsSnap.docs.map((d) => d.data());
    const totalCollected = rows
      .filter((r) => r.status === "paid")
      .reduce((sum, r) => sum + r.amount, 0);
    const totalPending = rows
      .filter((r) => r.status === "pending")
      .reduce((sum, r) => sum + r.amount, 0);
    return {type, from, to, rows, totalCollected, totalPending};
  }
  case "bet": {
    const betsSnap = await db
      .collection("bets")
      .where("createdAt", ">=", fromTs)
      .where("createdAt", "<", toTs)
      .get();
    return {type, from, to, rows: betsSnap.docs.map((d) => ({id: d.id, ...d.data()}))};
  }
  case "player": {
    if (!playerId) throw new HttpsError("invalid-argument", "playerId is required.");
    const matchStatsSnap = await db
      .collection("matchPlayerStats")
      .where("playerId", "==", playerId)
      .where("matchDate", ">=", fromTs)
      .where("matchDate", "<", toTs)
      .get();
    return {type, from, to, playerId, rows: matchStatsSnap.docs.map((d) => d.data())};
  }
  case "monthly": {
    const matchesSnap = await db
      .collection("matches")
      .where("date", ">=", fromTs)
      .where("date", "<", toTs)
      .get();
    return {type, from, to, rows: matchesSnap.docs.map((d) => ({id: d.id, ...d.data()}))};
  }
  default:
    throw new HttpsError("invalid-argument", `Unknown report type: ${type}`);
  }
});
