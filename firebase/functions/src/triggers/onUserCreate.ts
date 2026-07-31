import * as admin from "firebase-admin";
import {beforeUserCreated} from "firebase-functions/v2/identity";

/**
 * Provisions a `players/{uid}` doc the moment someone signs up, with the
 * default role of `player` and zeroed stats/turf fields. Admin/umpire
 * promotion happens afterwards via the `setUserRole` callable.
 */
export const onUserCreate = beforeUserCreated(async (event) => {
  const user = event.data;
  if (!user) return;

  const db = admin.firestore();
  await db
    .collection("players")
    .doc(user.uid)
    .set({
      name: user.displayName ?? "",
      nickname: "",
      mobileNumber: user.phoneNumber ?? "",
      photoUrl: user.photoURL ?? null,
      role: "player",
      isActive: true,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      stats: {
        totalMatches: 0,
        matchesWon: 0,
        matchesLost: 0,
        runs: 0,
        ballsFaced: 0,
        strikeRate: 0,
        fours: 0,
        sixes: 0,
        ducks: 0,
        highestScore: 0,
        wickets: 0,
        ballsBowled: 0,
        runsConceded: 0,
        economy: 0,
        catches: 0,
        runOuts: 0,
        playerOfMatchCount: 0,
      },
      turf: {totalDue: 0, totalPaid: 0, pendingAmount: 0},
      fcmTokens: [],
    });
});
