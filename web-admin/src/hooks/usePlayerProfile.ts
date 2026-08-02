import { doc, runTransaction, serverTimestamp, updateDoc } from "firebase/firestore";
import { db } from "../firebase";

export class UsernameTakenError extends Error {
  constructor(username: string) {
    super(`"${username}" is already taken.`);
  }
}

/** Self-serve profile edits (name/mobile only) — `nickname` is handled
 * separately by claimUsername below since it can only ever be set once. */
export async function updateProfile(input: {
  playerId: string;
  name: string;
  mobileNumber: string;
}) {
  await updateDoc(doc(db, "players", input.playerId), {
    name: input.name,
    mobileNumber: input.mobileNumber,
  });
}

/** One-time permanent username claim — mirrors mobile's
 * PlayerRemoteDatasource.claimUsername: reserves `usernames/{usernameLower}`
 * and sets `players/{playerId}.nickname` in the same transaction, so two
 * players racing for the same name can't both win. firestore.rules only
 * allows this update while `nickname` is still unset. */
export async function claimUsername(input: {
  playerId: string;
  username: string;
  name: string;
  mobileNumber: string;
}) {
  const usernameLower = input.username.toLowerCase();
  const usernameRef = doc(db, "usernames", usernameLower);
  const playerRef = doc(db, "players", input.playerId);

  await runTransaction(db, async (txn) => {
    const existing = await txn.get(usernameRef);
    if (existing.exists()) {
      throw new UsernameTakenError(usernameLower);
    }
    txn.set(usernameRef, { uid: input.playerId, createdAt: serverTimestamp() });
    txn.update(playerRef, {
      name: input.name,
      mobileNumber: input.mobileNumber,
      nickname: usernameLower,
    });
  });
}
