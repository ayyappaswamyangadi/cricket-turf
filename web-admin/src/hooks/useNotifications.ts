import { useEffect, useMemo, useState } from "react";
import { collection, limit, or, orderBy, query, where } from "firebase/firestore";
import { db } from "../firebase";
import { useCollection } from "./useCollection";
import { useAuth } from "./useAuth";
import type { AppNotification } from "../types/firestore";

/** Every notification either targeted at the signed-in player or
 * broadcast to everyone (`targetPlayerIds == null`), newest first —
 * mirrors mobile's NotificationRemoteDatasource.watchMyNotifications. */
export function useNotifications() {
  const { user } = useAuth();
  const uid = user?.uid ?? null;

  const q = useMemo(
    () =>
      uid
        ? query(
            collection(db, "notifications"),
            or(where("targetPlayerIds", "array-contains", uid), where("targetPlayerIds", "==", null)),
            orderBy("createdAt", "desc"),
            limit(100),
          )
        : null,
    [uid],
  );

  return useCollection<AppNotification>(q, (id, data) => ({
    id,
    ...(data as Omit<AppNotification, "id">),
  }));
}

function prefKey(uid: string) {
  return `last_seen_notifications_${uid}`;
}

/** Per-device "last opened notifications screen" watermark, same
 * approach as mobile's LastSeenNotificationsNotifier — notification docs
 * are Cloud-Functions-only writes, so there's no per-doc read flag to
 * derive an unread badge from instead. */
export function useUnreadNotificationCount() {
  const { user } = useAuth();
  const uid = user?.uid ?? null;
  const { data: notifications } = useNotifications();
  const [lastSeenAt, setLastSeenAt] = useState<number | null>(null);

  useEffect(() => {
    if (!uid) {
      setLastSeenAt(null);
      return;
    }
    const stored = localStorage.getItem(prefKey(uid));
    setLastSeenAt(stored ? Number(stored) : null);
  }, [uid]);

  const markSeenNow = () => {
    if (!uid) return;
    const now = Date.now();
    localStorage.setItem(prefKey(uid), String(now));
    setLastSeenAt(now);
  };

  const count = lastSeenAt == null
    ? notifications.length
    : notifications.filter((n) => n.createdAt.toMillis() > lastSeenAt).length;

  return { count, markSeenNow };
}
