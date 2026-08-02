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

  /// Admin-only cleanup — see MatchRemoteDatasource.deleteMatch for what
  /// gets removed and reversed (career stats, leaderboards, turf dues)
  /// alongside the match doc itself.
  Future<Result<void>> deleteMatch({required String matchId});

  /// Current umpire (or admin) hands scoring permission to someone else
  /// on the match, or (isInitial: true) the very first umpire is picked
  /// at the openers step — see MatchRemoteDatasource.transferUmpire.
  Future<Result<void>> transferUmpire({
    required String matchId,
    required String newUmpireId,
    required String transferredBy,
    bool isInitial = false,
  });
}
