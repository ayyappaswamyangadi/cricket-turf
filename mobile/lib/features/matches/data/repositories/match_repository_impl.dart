import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/utils/result.dart';
import '../../domain/entities/match.dart';
import '../../domain/entities/new_match_input.dart';
import '../../domain/repositories/match_repository.dart';
import '../datasources/match_remote_datasource.dart';

class MatchRepositoryImpl implements MatchRepository {
  MatchRepositoryImpl(this._datasource);

  final MatchRemoteDatasource _datasource;

  @override
  Stream<List<Match>> watchAllMatches() => _datasource.watchAllMatches();

  @override
  Stream<Match?> watchMatch(String matchId) => _datasource.watchMatch(matchId);

  @override
  Future<Result<String>> createMatch(NewMatchInput input) async {
    try {
      final id = await _datasource.createMatch(input);
      return Result.ok(id);
    } on ServerException catch (e) {
      return Result.err(UnknownFailure(e.message));
    }
  }

  @override
  Future<Result<void>> recordToss({
    required String matchId,
    required String winnerTeamId,
    required String decision,
    required String battingFirstTeamId,
  }) async {
    try {
      await _datasource.recordToss(
        matchId: matchId,
        winnerTeamId: winnerTeamId,
        decision: decision,
        battingFirstTeamId: battingFirstTeamId,
      );
      return const Result.ok(null);
    } on ServerException catch (e) {
      return Result.err(UnknownFailure(e.message));
    }
  }

  @override
  Future<Result<void>> deleteMatch({required String matchId}) async {
    try {
      await _datasource.deleteMatch(matchId: matchId);
      return const Result.ok(null);
    } on ServerException catch (e) {
      return Result.err(UnknownFailure(e.message));
    }
  }

  @override
  Future<Result<void>> transferUmpire({
    required String matchId,
    required String newUmpireId,
    required String transferredBy,
    bool isInitial = false,
  }) async {
    try {
      await _datasource.transferUmpire(
        matchId: matchId,
        newUmpireId: newUmpireId,
        transferredBy: transferredBy,
        isInitial: isInitial,
      );
      return const Result.ok(null);
    } on ServerException catch (e) {
      return Result.err(UnknownFailure(e.message));
    }
  }
}
