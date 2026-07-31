import 'package:flutter/material.dart';

import '../../../../core/widgets/placeholder_screen.dart';

/// Full scoreboard (worm graph, fall of wickets, batting/bowling
/// scorecards, ball-by-ball timeline) built in M6 against the innings/
/// balls Cloud-Functions-maintained authoritative data. For now this is a
/// safe landing spot so match_detail_screen's "View scoreboard" link
/// doesn't 404.
class ScoreboardScreen extends StatelessWidget {
  const ScoreboardScreen({required this.matchId, super.key});

  final String matchId;

  @override
  Widget build(BuildContext context) {
    return const PlaceholderScreen(title: 'Scoreboard');
  }
}
