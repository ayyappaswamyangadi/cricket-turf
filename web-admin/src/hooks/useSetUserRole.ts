import { httpsCallable } from "firebase/functions";
import { functions } from "../firebase";
import type { AppRole } from "../types/firestore";

export function useSetUserRole() {
  return async (targetUid: string, role: AppRole) => {
    const callable = httpsCallable(functions, "setUserRole");
    await callable({ targetUid, role });
  };
}
