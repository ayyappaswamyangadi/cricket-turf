import 'package:flutter/material.dart';

/// Seed colors the Material 3 `ColorScheme`s are generated from.
class AppColors {
  const AppColors._();

  static const Color seed = Color(0xFF2E7D32); // cricket-turf green
}

/// Scoring-specific colors that aren't part of Material 3's `ColorScheme`
/// (boundary/wicket/extra highlights on the outcome grid and scorecards).
/// Registered on both light and dark `ThemeData` via [ThemeExtension] so
/// these stay consistent instead of being hardcoded per-widget.
@immutable
class CricketColors extends ThemeExtension<CricketColors> {
  const CricketColors({
    required this.dotBall,
    required this.boundary,
    required this.six,
    required this.wicket,
    required this.extra,
  });

  final Color dotBall;
  final Color boundary;
  final Color six;
  final Color wicket;
  final Color extra;

  static const CricketColors light = CricketColors(
    dotBall: Color(0xFF9E9E9E),
    boundary: Color(0xFF1565C0),
    six: Color(0xFF6A1B9A),
    wicket: Color(0xFFC62828),
    extra: Color(0xFFEF6C00),
  );

  static const CricketColors dark = CricketColors(
    dotBall: Color(0xFFBDBDBD),
    boundary: Color(0xFF64B5F6),
    six: Color(0xFFCE93D8),
    wicket: Color(0xFFEF9A9A),
    extra: Color(0xFFFFB74D),
  );

  @override
  CricketColors copyWith({
    Color? dotBall,
    Color? boundary,
    Color? six,
    Color? wicket,
    Color? extra,
  }) {
    return CricketColors(
      dotBall: dotBall ?? this.dotBall,
      boundary: boundary ?? this.boundary,
      six: six ?? this.six,
      wicket: wicket ?? this.wicket,
      extra: extra ?? this.extra,
    );
  }

  @override
  CricketColors lerp(ThemeExtension<CricketColors>? other, double t) {
    if (other is! CricketColors) return this;
    return CricketColors(
      dotBall: Color.lerp(dotBall, other.dotBall, t)!,
      boundary: Color.lerp(boundary, other.boundary, t)!,
      six: Color.lerp(six, other.six, t)!,
      wicket: Color.lerp(wicket, other.wicket, t)!,
      extra: Color.lerp(extra, other.extra, t)!,
    );
  }
}
