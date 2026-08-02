import 'package:meta/meta.dart';

/// Everything the create-match form collects in one screen: match details
/// plus both teams' rosters. Passed as a single unit to
/// `MatchRepository.createMatch` so the match + both team docs can be
/// written atomically (see MatchRemoteDatasource.createMatch).
@immutable
class NewMatchInput {
  const NewMatchInput({
    required this.name,
    required this.date,
    required this.venue,
    required this.turfId,
    required this.overs,
    this.umpireId,
    required this.teamAName,
    required this.teamAPlayerIds,
    required this.teamACaptainId,
    this.teamAViceCaptainId,
    this.teamAWicketKeeperId,
    required this.teamBName,
    required this.teamBPlayerIds,
    required this.teamBCaptainId,
    this.teamBViceCaptainId,
    this.teamBWicketKeeperId,
    required this.createdBy,
  });

  final String name;
  final DateTime date;
  final String venue;
  final String turfId;
  final int overs;
  // Assigned later, at the openers step in live scoring — not known yet
  // at match creation time.
  final String? umpireId;

  final String teamAName;
  final List<String> teamAPlayerIds;
  final String teamACaptainId;
  final String? teamAViceCaptainId;
  final String? teamAWicketKeeperId;

  final String teamBName;
  final List<String> teamBPlayerIds;
  final String teamBCaptainId;
  final String? teamBViceCaptainId;
  final String? teamBWicketKeeperId;

  final String createdBy;

  List<String> get allPlayerIds => [...teamAPlayerIds, ...teamBPlayerIds];
}
