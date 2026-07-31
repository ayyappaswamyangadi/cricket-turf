import '../../../../core/utils/result.dart';
import '../entities/bet.dart';
import '../entities/bet_participant.dart';

abstract class BetRepository {
  /// Spec: "each match MAY have a friendly bet" — at most one per match.
  Stream<Bet?> watchBetForMatch(String matchId);

  /// A player's own betting history, across all matches.
  Stream<List<Bet>> watchMyBets(String playerId);

  Future<Result<void>> createBet({
    required String matchId,
    required num amountPerPlayer,
    required List<BetParticipant> participants,
    required String createdBy,
  });

  /// Admin-only: marks one participant's settlement leg (their win payout
  /// or their loss payment) as paid.
  Future<Result<void>> markSettlementPaid({
    required String betId,
    required String playerId,
  });
}
