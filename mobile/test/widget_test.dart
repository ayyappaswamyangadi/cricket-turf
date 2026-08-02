import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/app.dart';
import 'package:mobile/features/auth/domain/entities/app_role.dart';
import 'package:mobile/features/auth/domain/entities/app_user.dart';
import 'package:mobile/features/auth/presentation/providers/auth_providers.dart';

import 'helpers/fake_auth_repository.dart';

void main() {
  testWidgets('signed-out user is routed to the login screen', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(FakeAuthRepository())],
        child: const CricketTurfApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cricket Turf Manager'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
  });

  testWidgets('signed-in user lands on the home shell', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            FakeAuthRepository(
              initialUser: const AppUser(
                uid: 'u1',
                email: 'player@example.com',
                role: AppRole.player,
                emailVerified: true,
              ),
            ),
          ),
        ],
        child: const CricketTurfApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.sports_cricket_outlined), findsOneWidget);
  });
}
