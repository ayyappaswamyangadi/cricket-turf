import '../../../../core/utils/result.dart';
import '../entities/match.dart';
import '../entities/new_match_input.dart';

abstract class MatchRepository {
  Stream<List<Match>> watchAllMatches();

  Stream<Match?> watchMatch(String matchId);

  /// Admin-only. Writes the match doc plus both `teams` docs atomically —
  /// see MatchRemoteDatasource.createMatch for why this is one operation
  /// rather than three separate calls.
  Future<Result<String>> createMatch(NewMatchInput input);

  /// Umpire-only (for their assigned match) or admin. Used by the toss
  /// screen (M5) to move status scheduled -> toss_pending -> live.
  Future<Result<void>> recordToss({
    required String matchId,
    required String winnerTeamId,
    required String decision,
    required String battingFirstTeamId,
  });
}
