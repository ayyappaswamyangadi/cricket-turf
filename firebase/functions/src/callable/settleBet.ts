import * as admin from "firebase-admin";
import {HttpsError, onCall} from "firebase-functions/v2/https";

import {BetDoc, settleBet as settleBetImpl} from "../lib/betSettlement";

/**
 * Admin-only manual settlement trigger — normally settlement happens
 * automatically via `completeMatch` when the match finishes, but this
 * exists for the case where a bet needs (re-)settling independently
 * (e.g. the match result was corrected after the fact).
 */
export const settleBet = onCall<{betId: string; winningTeamId: "A" | "B"}>(
  async (request) => {
    if (request.auth?.token.role !== "admin") {
      throw new HttpsError("permission-denied", "Only an admin can settle bets.");
    }
    const {betId, winningTeamId} = request.data;
    const db = admin.firestore();
    const betSnap = await db.collection("bets").doc(betId).get();
    if (!betSnap.exists) {
      throw new HttpsError("not-found", "Bet not found.");
    }

    await settleBetImpl(db, betId, betSnap.data() as BetDoc, winningTeamId);
    return {success: true};
  }
);
