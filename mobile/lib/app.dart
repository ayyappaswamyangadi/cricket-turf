import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants/app_constants.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_mode_provider.dart';
import 'features/auth/presentation/providers/auth_providers.dart';
import 'features/notifications/data/fcm_client.dart';

class CricketTurfApp extends ConsumerWidget {
  const CricketTurfApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);

    // Registers/unregisters this device's FCM token whenever the signed-in
    // account changes — see FcmClient's doc for why this lives here rather
    // than in the auth controller itself (it's a cross-cutting concern,
    // not part of the sign-in/sign-up flow's own success/failure state).
    ref.listen(authStateProvider, (previous, next) {
      final previousUser = previous?.valueOrNull;
      final nextUser = next.valueOrNull;
      if (nextUser != null && previousUser?.uid != nextUser.uid) {
        ref.read(fcmClientProvider).registerForUser(nextUser.uid);
      } else if (nextUser == null && previousUser != null) {
        ref.read(fcmClientProvider).unregisterForUser(previousUser.uid);
      }
    });

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
      // Tapping anywhere outside a text field (e.g. after typing a phone
      // number on a numeric keypad, which has no "done" key to dismiss
      // itself) closes the keyboard — without this, nothing on screen
      // ever unfocuses it.
      builder: (context, child) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: child,
      ),
    );
  }
}
