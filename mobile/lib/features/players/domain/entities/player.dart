import 'package:meta/meta.dart';

import '../../../auth/domain/entities/app_role.dart';
import 'player_stats.dart';
import 'player_turf_summary.dart';

/// Mirrors `players/{playerId}` — see shared/firestore-schema.md. `role` is
/// display/query convenience only, copied from the Auth custom claim by
/// Cloud Functions; never used for authorization decisions here.
@immutable
class Player {
  const Player({
    required this.id,
    required this.name,
    required this.nickname,
    required this.mobileNumber,
    required this.role,
    required this.isActive,
    this.photoUrl,
    this.stats = const PlayerStats(),
    this.turf = const PlayerTurfSummary(),
    this.isGuest = false,
  });

  final String id;
  final String name;
  final String nickname;
  final String mobileNumber;
  final String? photoUrl;
  final AppRole role;
  final bool isActive;
  final PlayerStats stats;
  final PlayerTurfSummary turf;

  /// True only for players added via the admin/create-match "Add player"
  /// flow (PlayerRemoteDatasource.createPlayer) — no Firebase Auth
  /// account, so no one can ever sign in as this player's id. Defaults
  /// false so every pre-existing (real, signed-up) player doc — created
  /// before this field existed — is correctly treated as having an
  /// account, no backfill required. Used to keep guest players out of
  /// pools where an actual login is required, e.g. umpire assignment.
  final bool isGuest;

  String get displayName => nickname.isNotEmpty ? nickname : name;

  /// Name and a permanent username are mandatory before a player can
  /// start a match — both default to '' from the onUserCreate auth
  /// trigger until the player fills them in.
  bool get isProfileComplete => name.trim().isNotEmpty && nickname.trim().isNotEmpty;

  factory Player.fromMap(String id, Map<String, dynamic> map) {
    return Player(
      id: id,
      name: map['name'] as String? ?? '',
      nickname: map['nickname'] as String? ?? '',
      mobileNumber: map['mobileNumber'] as String? ?? '',
      photoUrl: map['photoUrl'] as String?,
      role: AppRole.fromClaim(map['role']),
      isActive: map['isActive'] as bool? ?? true,
      stats: PlayerStats.fromMap(map['stats'] as Map<String, dynamic>?),
      turf: PlayerTurfSummary.fromMap(map['turf'] as Map<String, dynamic>?),
      isGuest: map['isGuest'] as bool? ?? false,
    );
  }

  /// Only the self-serve fields a player (or admin) may write directly —
  /// stats/turf are Cloud-Functions-only per firestore.rules.
  Map<String, dynamic> toProfileUpdateMap() {
    return {
      'name': name,
      'nickname': nickname,
      'photoUrl': photoUrl,
      'mobileNumber': mobileNumber,
    };
  }
}
