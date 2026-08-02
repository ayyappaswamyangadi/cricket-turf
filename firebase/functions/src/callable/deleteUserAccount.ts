import * as admin from "firebase-admin";
import {HttpsError, onCall} from "firebase-functions/v2/https";

/**
 * Admin-only full account removal: deletes both the `players/{uid}` doc
 * and the Firebase Auth account. A plain Firestore delete (which
 * firestore.rules already allows an admin to do directly) only removes
 * the roster entry — the person could still sign back in and get a
 * fresh `players/{uid}` doc reprovisioned by onUserCreate. Deleting the
 * Auth account itself requires the Admin SDK, which only a Cloud
 * Function has, so this exists as a thin callable wrapper (same pattern
 * as setUserRole). Guest players (no Auth account — see Player.isGuest's
 * doc on mobile) simply have no matching Auth user to delete; that call
 * is a no-op error we swallow.
 */
export const deleteUserAccount = onCall<{targetUid: string}>(async (request) => {
  if (request.auth?.token.role !== "admin") {
    throw new HttpsError("permission-denied", "Only an admin can delete accounts.");
  }
  const {targetUid} = request.data;
  if (!targetUid) {
    throw new HttpsError("invalid-argument", "targetUid is required.");
  }
  if (targetUid === request.auth.uid) {
    throw new HttpsError("failed-precondition", "You can't delete your own account.");
  }

  await admin.firestore().collection("players").doc(targetUid).delete();
  try {
    await admin.auth().deleteUser(targetUid);
  } catch (e) {
    const code = (e as {code?: string}).code;
    if (code !== "auth/user-not-found") throw e;
  }

  return {success: true};
});
