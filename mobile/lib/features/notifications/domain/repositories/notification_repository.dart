import '../entities/app_notification.dart';

abstract class NotificationRepository {
  /// Every notification either targeted at [playerId] or broadcast to
  /// everyone (`targetPlayerIds == null`), newest first.
  Stream<List<AppNotification>> watchMyNotifications(String playerId);

  /// Registers this device's FCM token on the signed-in player's doc.
  /// Safe to call repeatedly (Firestore array-union de-dupes).
  Future<void> registerFcmToken(String playerId, String token);

  /// Removes a token — called when it's found to be invalid, or on
  /// sign-out, so a stale token doesn't keep receiving pushes for an
  /// account no longer signed in on this device.
  Future<void> removeFcmToken(String playerId, String token);
}
