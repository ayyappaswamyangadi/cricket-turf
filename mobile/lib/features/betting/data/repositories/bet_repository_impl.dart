import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/utils/result.dart';
import '../../domain/entities/bet.dart';
import '../../domain/entities/bet_participant.dart';
import '../../domain/repositories/bet_repository.dart';
import '../datasources/bet_remote_datasource.dart';

class BetRepositoryImpl implements BetRepository {
  BetRepositoryImpl(this._datasource);

  final BetRemoteDatasource _datasource;

  @override
  Stream<Bet?> watchBetForMatch(String matchId) => _datasource.watchBetForMatch(matchId);

  @override
  Stream<List<Bet>> watchMyBets(String playerId) => _datasource.watchMyBets(playerId);

  @override
  Future<Result<void>> createBet({
    required String matchId,
    required num amountPerPlayer,
    required List<BetParticipant> participants,
    required String createdBy,
  }) async {
    try {
      await _datasource.createBet(
        matchId: matchId,
        amountPerPlayer: amountPerPlayer,
        participants: participants,
        createdBy: createdBy,
      );
      return const Result.ok(null);
    } on ServerException catch (e) {
      return Result.err(UnknownFailure(e.message));
    }
  }

  @override
  Future<Result<void>> markSettlementPaid({
    required String betId,
    required String playerId,
  }) async {
    try {
      await _datasource.markSettlementPaid(betId, playerId);
      return const Result.ok(null);
    } on ServerException catch (e) {
      return Result.err(UnknownFailure(e.message));
    }
  }
}
