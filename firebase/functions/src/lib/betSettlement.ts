import * as admin from "firebase-admin";

import {notify} from "./notify";

export interface BetParticipant {
  playerId: string;
  teamPicked: "A" | "B";
}

export interface BetDoc {
  matchId: string;
  amountPerPlayer: number;
  participants: BetParticipant[];
  status: "open" | "settled";
}

/**
 * Equal-split settlement: the losers' pooled stakes are divided evenly
 * among the winners. Per spec example: 10 participants, ₹1000/head, 5 on
 * each side, Team A wins → 5 losers' ₹5000 pool split 5 ways = ₹1000 each
 * winner receives (their own stake nets out, so net gain is what matters
 * to the payer/receiver bookkeeping below).
 */
export async function settleBet(
  db: admin.firestore.Firestore,
  betId: string,
  bet: BetDoc,
  winningTeamId: "A" | "B"
): Promise<void> {
  if (bet.status === "settled") return;

  const winners = bet.participants.filter((p) => p.teamPicked === winningTeamId);
  const losers = bet.participants.filter((p) => p.teamPicked !== winningTeamId);

  if (winners.length === 0 || losers.length === 0) {
    // Everyone picked the same side — nothing to settle.
    await db.collection("bets").doc(betId).set(
      {
        status: "settled",
        settlement: {
          winningTeamId,
          winners: winners.map((w) => w.playerId),
          losers: losers.map((l) => l.playerId),
          payoutPerWinner: 0,
          payoutPerLoser: 0,
          perPlayerStatus: [],
        },
      },
      {merge: true}
    );
    return;
  }

  const totalPool = losers.length * bet.amountPerPlayer;
  const payoutPerWinner = totalPool / winners.length;

  const perPlayerStatus = [
    ...winners.map((w) => ({
      playerId: w.playerId,
      direction: "receive" as const,
      amount: payoutPerWinner,
      status: "pending" as const,
    })),
    ...losers.map((l) => ({
      playerId: l.playerId,
      direction: "pay" as const,
      amount: bet.amountPerPlayer,
      status: "pending" as const,
    })),
  ];

  await db.collection("bets").doc(betId).set(
    {
      status: "settled",
      settlement: {
        winningTeamId,
        winners: winners.map((w) => w.playerId),
        losers: losers.map((l) => l.playerId),
        payoutPerWinner,
        payoutPerLoser: bet.amountPerPlayer,
        perPlayerStatus,
      },
    },
    {merge: true}
  );

  await notify({
    type: "bet_settlement_pending",
    title: "Bet settled",
    body: `Team ${winningTeamId} won the bet — settle up with your winnings/losses.`,
    matchId: bet.matchId,
    targetPlayerIds: bet.participants.map((p) => p.playerId),
  });
}
