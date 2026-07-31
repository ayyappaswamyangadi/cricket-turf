import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:meta/meta.dart';

/// Mirrors `notifications/{notificationId}` — Cloud-Functions-only writes
/// (see firebase/functions/src/lib/notify.ts). This is the in-app inbox;
/// FCM push is a best-effort convenience on top of the same doc.
@immutable
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAt,
    this.matchId,
    this.data = const {},
  });

  final String id;
  final String type;
  final String title;
  final String body;
  final String? matchId;
  final DateTime createdAt;
  final Map<String, dynamic> data;

  factory AppNotification.fromMap(String id, Map<String, dynamic> map) {
    return AppNotification(
      id: id,
      type: map['type'] as String? ?? '',
      title: map['title'] as String? ?? '',
      body: map['body'] as String? ?? '',
      matchId: map['matchId'] as String?,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      data: Map<String, dynamic>.from(map['data'] as Map? ?? const {}),
    );
  }
}
