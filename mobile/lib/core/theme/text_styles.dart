import 'package:flutter/material.dart';

/// Reusable text styles not already covered by Material 3's `TextTheme`.
class AppTextStyles {
  const AppTextStyles._();

  static const TextStyle scoreDisplay = TextStyle(
    fontSize: 40,
    fontWeight: FontWeight.bold,
    letterSpacing: -0.5,
  );

  static const TextStyle overSummary = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
  );
}
