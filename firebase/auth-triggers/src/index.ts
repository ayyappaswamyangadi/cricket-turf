import * as admin from "firebase-admin";
// Deliberately the v1 SDK, not v2's `identity.beforeUserCreated`: that v2
// trigger is a *blocking* function, which Firebase only allows on
// projects upgraded to Identity Platform (GCIP) — a separate product
// from plain Firebase Auth, with its own account-level opt-in. We don't
// need to block or modify sign-up here, only react to it after the fact,
// so the older (still fully supported) v1 `functions.auth.user().onCreate`
// trigger is both sufficient and avoids that GCIP dependency entirely.
//
// This lives in its own codebase (see this directory's package.json doc
// comment) purely because deploying a v1-generation trigger from the same
// codebase as the v2 functions in ../functions hits a firebase-tools bug.
import * as functionsV1 from "firebase-functions/v1";

admin.initializeApp();

/**
 * Provisions a `players/{uid}` doc the moment someone signs up, with the
 * default role of `player` and zeroed stats/turf fields. Admin/umpire
 * promotion happens afterwards via the `setUserRole` callable.
 */
export const onUserCreate = functionsV1
  .runWith({memory: "256MB"})
  .auth.user()
  .onCreate(async (user) => {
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
        isGuest: false,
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
        },
        turf: {totalDue: 0, totalPaid: 0, pendingAmount: 0},
        fcmTokens: [],
      });
  });
