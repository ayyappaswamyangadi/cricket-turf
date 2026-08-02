import { httpsCallable } from "firebase/functions";
import { functions } from "../firebase";

export function useDeleteUser() {
  return async (targetUid: string) => {
    const callable = httpsCallable(functions, "deleteUserAccount");
    await callable({ targetUid });
  };
}
