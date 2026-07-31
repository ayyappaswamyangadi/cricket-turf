import * as admin from "firebase-admin";
import {onDocumentWritten} from "firebase-functions/v2/firestore";

import {computeInningsSummary} from "../lib/scoringMath";
import {BallDoc} from "../lib/types";

/**
 * Sole authoritative writer of the `innings/{inningsId}` live summary
 * (runs/wickets/overs/extras/run-rate/target fields). Recomputes by
 * replaying ALL `balls` docs for the innings rather than incrementing —
 * replay is idempotent and self-healing if a single write is retried or
 * arrives out of order during a flaky connection.
 */
export const onBallWrite = onDocumentWritten(
  "balls/{ballId}",
  async (event) => {
    const after = event.data?.after;
    const before = event.data?.before;
    const ballData = (after?.exists ? after.data() : before?.data()) as
      | BallDoc
      | undefined;
    if (!ballData) return;

    const db = admin.firestore();
    const inningsRef = db.collection("innings").doc(ballData.inningsId);
    const inningsSnap = await inningsRef.get();
    if (!inningsSnap.exists) return;
    const innings = inningsSnap.data() as {
      matchId: string;
      inningsNo: 1 | 2;
    };

    const matchSnap = await db.collection("matches").doc(innings.matchId).get();
    if (!matchSnap.exists) return;
    const match = matchSnap.data() as {overs: number};

    let target: number | null = null;
    if (innings.inningsNo === 2) {
      const firstInningsSnap = await db
        .collection("innings")
        .doc(`${innings.matchId}_1`)
        .get();
      const firstInningsRuns = firstInningsSnap.data()?.runs ?? 0;
      target = firstInningsRuns + 1;
    }

    const ballsSnap = await db
      .collection("balls")
      .where("inningsId", "==", ballData.inningsId)
      .get();
    const deliveries = ballsSnap.docs.map((d) => d.data() as BallDoc);

    const summary = computeInningsSummary(deliveries, match.overs, target);

    await inningsRef.set(summary, {merge: true});
  }
);
