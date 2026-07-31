import '../../../../core/utils/result.dart';
import '../../../auth/domain/entities/app_role.dart';
import '../entities/player.dart';

abstract class PlayerRepository {
  Stream<Player?> watchPlayer(String playerId);

  Stream<List<Player>> watchActivePlayers();

  Future<Result<void>> updateProfile({
    required String playerId,
    required String name,
    required String nickname,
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
