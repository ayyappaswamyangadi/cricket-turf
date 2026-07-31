import * as admin from "firebase-admin";
import {HttpsError, onCall} from "firebase-functions/v2/https";

type Role = "admin" | "umpire" | "player";
const VALID_ROLES: Role[] = ["admin", "umpire", "player"];

/**
 * Admin-only: sets the Auth custom claim that Firestore/Storage rules and
 * the app's router actually trust. Also mirrors the role onto
 * `players/{uid}.role` for display/query convenience only.
 */
export const setUserRole = onCall<{targetUid: string; role: Role}>(async (request) => {
  if (request.auth?.token.role !== "admin") {
    throw new HttpsError("permission-denied", "Only an admin can change roles.");
  }
  const {targetUid, role} = request.data;
  if (!targetUid || !VALID_ROLES.includes(role)) {
    throw new HttpsError("invalid-argument", "targetUid and a valid role are required.");
  }

  await admin.auth().setCustomUserClaims(targetUid, {role});
  await admin.firestore().collection("players").doc(targetUid).set({role}, {merge: true});

  return {success: true};
});
