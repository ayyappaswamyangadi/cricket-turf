import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/app.dart';

void main() {
  testWidgets('App boots to the home shell', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: CricketTurfApp()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cricket Turf Manager'), findsOneWidget);
    expect(find.byIcon(Icons.sports_cricket_outlined), findsOneWidget);
  });
}
