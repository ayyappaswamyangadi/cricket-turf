import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/router/route_names.dart';
import '../presentation/providers/notification_providers.dart';

/// Requests notification permission, registers this device's FCM token,
/// and wires notification taps to deep-link into the app. Called once
/// per sign-in from app.dart (see its `ref.listen(authStateProvider...)`)
/// — safe to call multiple times since Firestore's `arrayUnion` de-dupes
/// tokens and re-attaching the `FirebaseMessaging` listeners per session
/// is harmless.
class FcmClient {
  FcmClient(this._ref);

  final Ref _ref;
  String? _lastToken;

  Future<void> registerForUser(String playerId) async {
    // Guards against firing before main.dart's Firebase.initializeApp()
    // resolves (or in dev/test environments with no Firebase project
    // configured at all) — this is a real startup-ordering possibility,
    // not just a test convenience, since `ref.listen(authStateProvider)`
    // could in principle observe a sign-in before that completes.
    if (Firebase.apps.isEmpty) return;
    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(alert: true, badge: true, sound: true);

    final token = await messaging.getToken();
    if (token != null) {
      _lastToken = token;
      await _ref.read(notificationRepositoryProvider).registerFcmToken(playerId, token);
    }

    messaging.onTokenRefresh.listen((newToken) async {
      _lastToken = newToken;
      await _ref
          .read(notificationRepositoryProvider)
          .registerFcmToken(playerId, newToken);
    });

    FirebaseMessaging.onMessageOpenedApp.listen(_handleTap);
    final initialMessage = await messaging.getInitialMessage();
    if (initialMessage != null) _handleTap(initialMessage);
  }

  Future<void> unregisterForUser(String playerId) async {
    if (_lastToken == null) return;
    await _ref
        .read(notificationRepositoryProvider)
        .removeFcmToken(playerId, _lastToken!);
  }

  /// The router itself already gates umpire/admin-only destinations, so
  /// this just requests the match detail screen, which is readable by
  /// any signed-in player regardless of notification type.
  void _handleTap(RemoteMessage message) {
    final matchId = message.data['matchId'] as String?;
    if (matchId == null || matchId.isEmpty) return;
    final context = rootNavigatorKey.currentContext;
    if (context == null) return;
    GoRouter.of(context).push(RouteNames.matchDetailPath(matchId));
  }
}

/// One [FcmClient] per app lifetime (not per sign-in) so `_lastToken` is
/// remembered across a sign-out immediately followed by a sign-in — see
/// app.dart's `ref.listen(authStateProvider, ...)`, the only caller.
final fcmClientProvider = Provider<FcmClient>(FcmClient.new);
