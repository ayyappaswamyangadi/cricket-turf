import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:meta/meta.dart';

import 'match_result.dart';
import 'match_status.dart';
import 'toss_result.dart';

/// Mirrors `matches/{matchId}` — see shared/firestore-schema.md.
@immutable
class Match {
  const Match({
    required this.id,
    required this.name,
    required this.date,
    required this.venue,
    required this.turfId,
    required this.overs,
    required this.teamAId,
    required this.teamBId,
    required this.playerIds,
    required this.umpireId,
    required this.status,
    required this.createdBy,
    required this.createdAt,
    this.toss,
    this.battingFirstTeamId,
    this.currentInningsNo,
    this.result,
    this.turfHoursPlayed,
    this.turfCostTotal,
  });

  final String id;
  final String name;
  final DateTime date;
  final String venue;
  final String turfId;
  final int overs;
  final String teamAId;
  final String teamBId;
  final List<String> playerIds;
  final String umpireId;
  final MatchStatus status;
  final TossResult? toss;
  final String? battingFirstTeamId;
  final int? currentInningsNo;
  final MatchResult? result;
  final num? turfHoursPlayed;
  final num? turfCostTotal;
  final String createdBy;
  final DateTime createdAt;

  bool get isUpcoming =>
      status == MatchStatus.scheduled || status == MatchStatus.tossPending;
  bool get isLive =>
      status == MatchStatus.live || status == MatchStatus.inningsBreak;
  bool get isCompleted => status == MatchStatus.completed;

  factory Match.fromMap(String id, Map<String, dynamic> map) {
    return Match(
      id: id,
      name: map['name'] as String? ?? '',
      date: (map['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      venue: map['venue'] as String? ?? '',
      turfId: map['turfId'] as String? ?? '',
      overs: (map['overs'] as num?)?.toInt() ?? 0,
      teamAId: map['teamAId'] as String? ?? '',
      teamBId: map['teamBId'] as String? ?? '',
      playerIds: List<String>.from(map['playerIds'] as List? ?? const []),
      umpireId: map['umpireId'] as String? ?? '',
      status: MatchStatus.fromValue(map['status'] as String?),
      toss: TossResult.tryFromMap(map['toss'] as Map<String, dynamic>?),
      battingFirstTeamId: map['battingFirstTeamId'] as String?,
      currentInningsNo: (map['currentInningsNo'] as num?)?.toInt(),
      result: MatchResult.tryFromMap(map['result'] as Map<String, dynamic>?),
      turfHoursPlayed: map['turfHoursPlayed'] as num?,
      turfCostTotal: map['turfCostTotal'] as num?,
      createdBy: map['createdBy'] as String? ?? '',
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}
