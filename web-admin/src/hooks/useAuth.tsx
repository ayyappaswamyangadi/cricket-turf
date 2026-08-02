import {
  createContext,
  useContext,
  useEffect,
  useState,
  type ReactNode,
} from "react";
import {
  createUserWithEmailAndPassword,
  onIdTokenChanged,
  sendEmailVerification,
  signInWithCustomToken,
  signInWithEmailAndPassword,
  signOut as firebaseSignOut,
  type User,
} from "firebase/auth";
import { httpsCallable } from "firebase/functions";
import { auth, functions } from "../firebase";
import type { AppRole } from "../types/firestore";

interface AuthState {
  user: User | null;
  role: AppRole | null;
  loading: boolean;
  signIn: (email: string, password: string) => Promise<void>;
  signUp: (email: string, password: string) => Promise<void>;
  /** Triggers the requestOtp Cloud Function, which emails a 6-digit code
   * to an *existing* account (not a signup path) — mirrors mobile's
   * AuthRepository.requestOtp. */
  requestOtp: (email: string) => Promise<void>;
  /** Exchanges a code for a signed-in session: verifyOtp checks it
   * server-side and mints a custom token, which is the only way a
   * Cloud Function can hand a client a real Firebase Auth session —
   * mirrors mobile's verifyOtpAndSignIn. */
  verifyOtp: (email: string, code: string) => Promise<void>;
  resendVerification: () => Promise<void>;
  /** Reloads the current user from Firebase Auth and re-derives
   * `user`/`role` state directly, rather than waiting on
   * onIdTokenChanged (which won't necessarily refire since the token
   * itself may not change) — the web equivalent of mobile's
   * VerifyEmailScreen._checkVerified. Returns the refreshed user so a
   * caller can check emailVerified without racing this state update. */
  refreshUser: () => Promise<User | null>;
  signOut: () => Promise<void>;
}

const AuthContext = createContext<AuthState | undefined>(undefined);

// Both admins and players/umpires sign in here — role determines which
// section of the app (admin dashboard vs player app) they land in after
// sign-in (see App.tsx). firestore.rules is what actually enforces the
// resulting access, not this claim check.
export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<User | null>(null);
  const [role, setRole] = useState<AppRole | null>(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    return onIdTokenChanged(auth, async (nextUser) => {
      setUser(nextUser);
      if (nextUser) {
        const tokenResult = await nextUser.getIdTokenResult();
        setRole((tokenResult.claims.role as AppRole | undefined) ?? "player");
      } else {
        setRole(null);
      }
      setLoading(false);
    });
  }, []);

  const signIn = async (email: string, password: string) => {
    await signInWithEmailAndPassword(auth, email, password);
  };

  // A new player profile is set up automatically by the onUserCreate
  // auth trigger (firebase/auth-triggers) once this account exists — no
  // client-side doc creation needed, same as mobile's signup flow.
  const signUp = async (email: string, password: string) => {
    const credential = await createUserWithEmailAndPassword(auth, email, password);
    await sendEmailVerification(credential.user);
  };

  const requestOtp = async (email: string) => {
    const callable = httpsCallable<{ email: string }, { success: true }>(functions, "requestOtp");
    await callable({ email });
  };

  const verifyOtp = async (email: string, code: string) => {
    const callable = httpsCallable<{ email: string; code: string }, { token: string }>(
      functions,
      "verifyOtp",
    );
    const result = await callable({ email, code });
    await signInWithCustomToken(auth, result.data.token);
  };

  const resendVerification = async () => {
    if (auth.currentUser) await sendEmailVerification(auth.currentUser);
  };

  const refreshUser = async () => {
    await auth.currentUser?.reload();
    const refreshed = auth.currentUser;
    setUser(refreshed);
    if (refreshed) {
      const tokenResult = await refreshed.getIdTokenResult();
      setRole((tokenResult.claims.role as AppRole | undefined) ?? "player");
    }
    return refreshed;
  };

  const signOut = () => firebaseSignOut(auth);

  return (
    <AuthContext.Provider
      value={{
        user,
        role,
        loading,
        signIn,
        signUp,
        requestOtp,
        verifyOtp,
        resendVerification,
        refreshUser,
        signOut,
      }}
    >
      {children}
    </AuthContext.Provider>
  );
}

export function useAuth(): AuthState {
  const context = useContext(AuthContext);
  if (!context) throw new Error("useAuth must be used within AuthProvider");
  return context;
}
