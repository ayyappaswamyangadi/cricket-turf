import 'package:flutter/material.dart';

import '../../../../core/widgets/placeholder_screen.dart';

/// The signed-in player's own profile: name, nickname, photo, career stats,
/// turf dues, betting history. Built in M4.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderScreen(title: 'Profile');
  }
}
