import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/utils/result.dart';
import '../../../auth/domain/entities/app_role.dart';
import '../../domain/entities/player.dart';
import '../../domain/repositories/player_repository.dart';
import '../datasources/player_remote_datasource.dart';

class PlayerRepositoryImpl implements PlayerRepository {
  PlayerRepositoryImpl(this._datasource);

  final PlayerRemoteDatasource _datasource;

  @override
  Stream<Player?> watchPlayer(String playerId) =>
      _datasource.watchPlayer(playerId);

  @override
  Stream<List<Player>> watchActivePlayers() =>
      _datasource.watchActivePlayers();

  @override
  Future<Result<String>> createPlayer({
    required String name,
    String nickname = '',
    String mobileNumber = '',
  }) async {
    try {
      final id = await _datasource.createPlayer(
        name: name,
        nickname: nickname,
        mobileNumber: mobileNumber,
      );
      return Result.ok(id);
    } on ServerException catch (e) {
      return Result.err(UnknownFailure(e.message));
    }
  }

  @override
  Future<Result<void>> updateProfile({
    required String playerId,
    required String name,
    required String nickname,
    String? photoUrl,
    String? mobileNumber,
  }) async {
    try {
      await _datasource.updateProfile(playerId, {
        'name': name,
        'nickname': nickname,
        'photoUrl': ?photoUrl,
        'mobileNumber': ?mobileNumber,
      });
      return const Result.ok(null);
    } on ServerException catch (e) {
      return Result.err(UnknownFailure(e.message));
    }
  }

  @override
  Future<Result<void>> claimUsername({
    required String playerId,
    required String username,
    required String name,
    String? photoUrl,
    String? mobileNumber,
  }) async {
    try {
      await _datasource.claimUsername(
        playerId: playerId,
        usernameLower: username.toLowerCase(),
        otherProfileFields: {
          'name': name,
          'photoUrl': ?photoUrl,
          'mobileNumber': ?mobileNumber,
        },
      );
      return const Result.ok(null);
    } on UsernameTakenException {
      return const Result.err(ValidationFailure('Username already taken.'));
    } on ServerException catch (e) {
      return Result.err(UnknownFailure(e.message));
    }
  }

  @override
  Future<Result<void>> setActive({
    required String playerId,
    required bool isActive,
  }) async {
    try {
      await _datasource.setActive(playerId, isActive);
      return const Result.ok(null);
    } on ServerException catch (e) {
      return Result.err(UnknownFailure(e.message));
    }
  }

  @override
  Future<Result<void>> setRole({
    required String playerId,
    required AppRole role,
  }) async {
    try {
      await _datasource.setRole(playerId, role);
      return const Result.ok(null);
    } on ServerException catch (e) {
      return Result.err(UnknownFailure(e.message));
    }
  }
}
