import '../../../../core/utils/result.dart';
import '../../../auth/domain/entities/app_role.dart';
import '../entities/player.dart';

abstract class PlayerRepository {
  Stream<Player?> watchPlayer(String playerId);

  Stream<List<Player>> watchActivePlayers();

  /// Admin-only: creates a `players/{autoId}` doc directly, without that
  /// person signing up themselves — for people who just show up to play
  /// and don't need app login (they can be promoted/linked to an account
  /// later; nothing here requires a matching Firebase Auth user).
  Future<Result<String>> createPlayer({
    required String name,
    String nickname,
    String mobileNumber,
  });

  Future<Result<void>> updateProfile({
    required String playerId,
    required String name,
    required String nickname,
    String? photoUrl,
    String? mobileNumber,
  });

  /// One-time username claim: atomically reserves [username] (lowercased
  /// internally) and sets it as this player's permanent nickname. On a
  /// collision, fails with a [ValidationFailure] whose message is
  /// exactly "Username already taken." — callers check for that literal
  /// string to decide whether to offer alternative-username suggestions.
  /// See PlayerRemoteDatasource.claimUsername's doc for why this can't
  /// just be a plain update.
  Future<Result<void>> claimUsername({
    required String playerId,
    required String username,
    required String name,
    String? photoUrl,
    String? mobileNumber,
  });

  /// Admin-only: mobileNumber/isActive can't be set by the player
  /// themselves per firestore.rules — this path is for the admin roster
  /// screen only.
  Future<Result<void>> setActive({
    required String playerId,
    required bool isActive,
  });

  /// Admin-only: calls the `setUserRole` Cloud Function callable, which
  /// sets the Auth custom claim (the actual authorization source of
  /// truth) and mirrors it onto `players/{id}.role` for display.
  Future<Result<void>> setRole({
    required String playerId,
    required AppRole role,
  });
}
