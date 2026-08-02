import 'package:meta/meta.dart';

import 'app_role.dart';

/// The signed-in user, as far as auth/routing care: identity + role. Full
/// profile data (name, nickname, stats, turf dues) lives on `players/{uid}`
/// and is loaded separately by the players feature — this entity only
/// carries what's available directly from the Firebase Auth token.
@immutable
class AppUser {
  const AppUser({
    required this.uid,
    required this.email,
    required this.role,
    required this.emailVerified,
  });

  final String uid;
  final String? email;
  final AppRole role;
  final bool emailVerified;
}
