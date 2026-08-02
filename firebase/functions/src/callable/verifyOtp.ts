import * as crypto from "crypto";
import * as admin from "firebase-admin";
import {HttpsError, onCall} from "firebase-functions/v2/https";

const MAX_ATTEMPTS = 5;

function hashCode(code: string): string {
  return crypto.createHash("sha256").update(code).digest("hex");
}

/**
 * Verifies a code sent by requestOtp and mints a custom token — Cloud
 * Functions can't sign a client in directly, so the client exchanges
 * this for a real session via `signInWithCustomToken`.
 */
export const verifyOtp = onCall<{email: string; code: string}>(async (request) => {
  const email = request.data.email?.trim().toLowerCase();
  const code = request.data.code?.trim();
  if (!email || !code) {
    throw new HttpsError("invalid-argument", "Email and code are required.");
  }

  const docRef = admin.firestore().collection("otpRequests").doc(email);
  const snap = await docRef.get();
  if (!snap.exists) {
    throw new HttpsError("not-found", "Request a new code first.");
  }
  const data = snap.data()!;

  if (Date.now() > (data.expiresAt as number)) {
    await docRef.delete();
    throw new HttpsError("deadline-exceeded", "Code expired — request a new one.");
  }
  if ((data.attempts as number) >= MAX_ATTEMPTS) {
    await docRef.delete();
    throw new HttpsError("resource-exhausted", "Too many attempts — request a new code.");
  }
  if (hashCode(code) !== data.codeHash) {
    await docRef.update({attempts: admin.firestore.FieldValue.increment(1)});
    throw new HttpsError("permission-denied", "Incorrect code.");
  }

  await docRef.delete();
  const token = await admin.auth().createCustomToken(data.uid as string);
  return {token};
});
