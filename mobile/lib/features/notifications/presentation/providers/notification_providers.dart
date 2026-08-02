import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/datasources/notification_remote_datasource.dart';
import '../../data/repositories/notification_repository_impl.dart';
import '../../domain/entities/app_notification.dart';
import '../../domain/repositories/notification_repository.dart';

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  return NotificationRepositoryImpl(
    NotificationRemoteDatasource(FirebaseFirestore.instance),
  );
});

final myNotificationsProvider = StreamProvider<List<AppNotification>>((ref) {
  final uid = ref.watch(authStateProvider).valueOrNull?.uid;
  if (uid == null) return Stream.value(const []);
  return ref.watch(notificationRepositoryProvider).watchMyNotifications(uid);
});

/// When the signed-in player last opened the notifications screen —
/// notification docs are Cloud-Functions-only writes (see
/// firestore.rules), so there's no per-notification "read" flag a client
/// can set; this watermark (persisted to this device's local storage,
/// keyed per-account) is what the unread badge is derived against
/// instead. Deliberately per-device, not synced through Firestore — an
/// "unread on this phone" badge is the expected behavior, and it means
/// no rules/schema changes were needed to add it.
class LastSeenNotificationsNotifier extends Notifier<DateTime?> {
  String? _uid;

  @override
  DateTime? build() {
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    _uid = uid;
    if (uid != null) _load(uid);
    return null;
  }

  Future<void> _load(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getInt(_prefKey(uid));
    // Bail if the signed-in account changed while this async load was in
    // flight — don't apply a stale account's watermark to the new one.
    if (stored == null || _uid != uid) return;
    state = DateTime.fromMillisecondsSinceEpoch(stored);
  }

  Future<void> markSeenNow() async {
    final uid = _uid;
    if (uid == null) return;
    final now = DateTime.now();
    state = now;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefKey(uid), now.millisecondsSinceEpoch);
  }

  String _prefKey(String uid) => 'last_seen_notifications_$uid';
}

final lastSeenNotificationsAtProvider =
    NotifierProvider<LastSeenNotificationsNotifier, DateTime?>(
  LastSeenNotificationsNotifier.new,
);

final unreadNotificationCountProvider = Provider<int>((ref) {
  final notifications = ref.watch(myNotificationsProvider).valueOrNull ?? const [];
  final lastSeenAt = ref.watch(lastSeenNotificationsAtProvider);
  if (lastSeenAt == null) return notifications.length;
  return notifications.where((n) => n.createdAt.isAfter(lastSeenAt)).length;
});
