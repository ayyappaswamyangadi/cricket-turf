import 'package:flutter/material.dart';

import '../../../../core/constants/app_constants.dart';

/// Shown only for the brief moment while `authStateProvider`'s first event
/// hasn't arrived yet (Firebase restoring a persisted session). The
/// router's redirect sends the user on to /login or /home as soon as it
/// resolves — this screen never has its own navigation logic.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.sports_cricket,
              size: 64,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(AppConstants.appName, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 24),
            const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
