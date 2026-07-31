/**
 * One-time script to set the very first admin custom claim, since no admin
 * exists yet to use the in-app `setUserRole` callable. Run manually, once:
 *
 *   1. Download a service account key: Firebase Console → Project Settings
 *      → Service Accounts → Generate new private key. Save it OUTSIDE this
 *      repo (never commit it) and point GOOGLE_APPLICATION_CREDENTIALS at it.
 *   2. GOOGLE_APPLICATION_CREDENTIALS=/path/to/key.json \
 *        npx ts-node scripts/bootstrapAdmin.ts <uid-of-first-admin>
 *
 * After this, that account can promote/demote everyone else via the
 * `setUserRole` callable — this script should never need to run again.
 */
import * as admin from "firebase-admin";

async function main(): Promise<void> {
  const uid = process.argv[2];
  if (!uid) {
    console.error("Usage: ts-node scripts/bootstrapAdmin.ts <uid>");
    process.exit(1);
  }

  admin.initializeApp();
  await admin.auth().setCustomUserClaims(uid, {role: "admin"});
  await admin.firestore().collection("players").doc(uid).set({role: "admin"}, {merge: true});

  console.log(`✓ ${uid} is now an admin.`);
  process.exit(0);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
