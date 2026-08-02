import { addDoc, collection, serverTimestamp } from "firebase/firestore";
import { db } from "../firebase";

const emptyStats = {
  totalMatches: 0,
  matchesWon: 0,
  matchesLost: 0,
  runs: 0,
  ballsFaced: 0,
  strikeRate: 0,
  fours: 0,
  sixes: 0,
  ducks: 0,
  timesOut: 0,
  average: 0,
  highestScore: 0,
  wickets: 0,
  ballsBowled: 0,
  runsConceded: 0,
  economy: 0,
  catches: 0,
  runOuts: 0,
  playerOfMatchCount: 0,
};

/** Adds a "guest" player who doesn't have — and never needs — an app
 * account: just a name kept on the roster for future matches. Mirrors
 * mobile's PlayerRemoteDatasource.createPlayer, shared between admin's
 * player management and (here) the create-match flow, matching
 * firestore.rules' "any signed-in user can add a guest player" rule. */
export async function createGuestPlayer(input: {
  name: string;
  nickname: string;
  mobileNumber: string;
}): Promise<string> {
  const docRef = await addDoc(collection(db, "players"), {
    name: input.name,
    nickname: input.nickname,
    mobileNumber: input.mobileNumber,
    photoUrl: null,
    role: "player",
    isActive: true,
    createdAt: serverTimestamp(),
    stats: emptyStats,
    turf: { totalDue: 0, totalPaid: 0, pendingAmount: 0 },
    fcmTokens: [],
    isGuest: true,
  });
  return docRef.id;
}
