import * as crypto from "crypto";
import * as admin from "firebase-admin";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { defineSecret } from "firebase-functions/params";
import * as nodemailer from "nodemailer";

const gmailUser = defineSecret("GMAIL_USER");
const gmailAppPassword = defineSecret("GMAIL_APP_PASSWORD");

const OTP_TTL_MS = 5 * 60 * 1000;
const RESEND_COOLDOWN_MS = 60 * 1000;

function hashCode(code: string): string {
  return crypto.createHash("sha256").update(code).digest("hex");
}

/**
 * Emails a 6-digit sign-in code to an *existing* account — OTP is an
 * alternative to password for signing in, not a way to create a new
 * account (signup stays password + email-verification only, see
 * signUpWithEmail). The code itself is never stored in plaintext — only
 * its hash — and otpRequests/{email} is Admin-SDK-only (see
 * firestore.rules), so nothing here is readable by the client that
 * requested it.
 */
export const requestOtp = onCall<{ email: string }>(
  { secrets: [gmailUser, gmailAppPassword] },
  async (request) => {
    const email = request.data.email?.trim().toLowerCase();
    if (!email) {
      throw new HttpsError("invalid-argument", "Email is required.");
    }

    let uid: string;
    try {
      uid = (await admin.auth().getUserByEmail(email)).uid;
    } catch {
      throw new HttpsError("not-found", "No account found with that email.");
    }

    const docRef = admin.firestore().collection("otpRequests").doc(email);
    const existing = await docRef.get();
    const now = Date.now();
    const lastRequestedAt = existing.data()?.lastRequestedAt as
      | number
      | undefined;
    if (lastRequestedAt && now - lastRequestedAt < RESEND_COOLDOWN_MS) {
      throw new HttpsError(
        "resource-exhausted",
        "Please wait a moment before requesting another code.",
      );
    }

    const code = crypto.randomInt(100000, 1000000).toString();
    await docRef.set({
      uid,
      codeHash: hashCode(code),
      expiresAt: now + OTP_TTL_MS,
      attempts: 0,
      lastRequestedAt: now,
    });

    const transport = nodemailer.createTransport({
      service: "gmail",
      auth: { user: gmailUser.value(), pass: gmailAppPassword.value() },
    });
    await transport.sendMail({
      from: `Cricket Turf Manager <${gmailUser.value()}>`,
      to: email,
      subject: "Your sign-in code",
      text: `Your sign-in code is ${code}. It expires in 5 minutes.`,
    });

    return { success: true };
  },
);
