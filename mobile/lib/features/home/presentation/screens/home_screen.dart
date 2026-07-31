import 'package:flutter/material.dart';

/// Dashboard: upcoming match, recent match, live match banner, quick score,
/// pending turf payments, top scorer/bowler, current leaderboard.
/// Populated once matches/turf/statistics providers exist (M4/M7/M10).
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cricket Turf Manager')),
      body: const Center(child: Text('Dashboard — coming in later milestones')),
    );
  }
}
