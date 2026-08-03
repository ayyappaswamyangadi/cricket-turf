import 'package:meta/meta.dart';

/// Pure, testable state for the create-match form's team-selection step —
/// checkbox assignment of players to Team A/Team B plus captain/vice
/// captain/wicket-keeper per team (per the product spec's "checkbox
/// selection" option). Kept Flutter-free like the scoring engine so the
/// assignment rules (a player can't be on both teams, a role-holder must
/// be a member of that team) are unit-testable without pumping a widget.
@immutable
class TeamSelectionState {
  const TeamSelectionState({
    this.teamAPlayerIds = const {},
    this.teamBPlayerIds = const {},
    this.teamACaptainId,
    this.teamAViceCaptainId,
    this.teamAWicketKeeperId,
    this.teamBCaptainId,
    this.teamBViceCaptainId,
    this.teamBWicketKeeperId,
  });

  final Set<String> teamAPlayerIds;
  final Set<String> teamBPlayerIds;
  final String? teamACaptainId;
  final String? teamAViceCaptainId;
  final String? teamAWicketKeeperId;
  final String? teamBCaptainId;
  final String? teamBViceCaptainId;
  final String? teamBWicketKeeperId;

  /// 'A', 'B', or null if unassigned.
  String? assignedSide(String playerId) {
    if (teamAPlayerIds.contains(playerId)) return 'A';
    if (teamBPlayerIds.contains(playerId)) return 'B';
    return null;
  }

  /// Assigns [playerId] to [side] ('A' or 'B'), removing it from the other
  /// team first if it was already assigned there. Assigning to the side a
  /// player is already on instead unassigns them (checkbox toggle
  /// semantics) — clearing any role they held on that team.
  TeamSelectionState toggle(String playerId, String side) {
    final onA = teamAPlayerIds.contains(playerId);
    final onB = teamBPlayerIds.contains(playerId);

    if (side == 'A' && onA) return _removeFromTeam(playerId, 'A');
    if (side == 'B' && onB) return _removeFromTeam(playerId, 'B');

    var next = this;
    if (onA) next = next._removeFromTeam(playerId, 'A');
    if (onB) next = next._removeFromTeam(playerId, 'B');

    if (side == 'A') {
      return next._copyWith(teamAPlayerIds: {...next.teamAPlayerIds, playerId});
    }
    return next._copyWith(teamBPlayerIds: {...next.teamBPlayerIds, playerId});
  }

  TeamSelectionState _removeFromTeam(String playerId, String side) {
    if (side == 'A') {
      return _copyWith(
        teamAPlayerIds: teamAPlayerIds.difference({playerId}),
        teamACaptainId: teamACaptainId == playerId ? _unset : teamACaptainId,
        teamAViceCaptainId:
            teamAViceCaptainId == playerId ? _unset : teamAViceCaptainId,
        teamAWicketKeeperId:
            teamAWicketKeeperId == playerId ? _unset : teamAWicketKeeperId,
      );
    }
    return _copyWith(
      teamBPlayerIds: teamBPlayerIds.difference({playerId}),
      teamBCaptainId: teamBCaptainId == playerId ? _unset : teamBCaptainId,
      teamBViceCaptainId:
          teamBViceCaptainId == playerId ? _unset : teamBViceCaptainId,
      teamBWicketKeeperId:
          teamBWicketKeeperId == playerId ? _unset : teamBWicketKeeperId,
    );
  }

  /// Only accepts [playerId]s that are already members of the relevant
  /// team — callers (the role dropdown) should only ever offer that
  /// team's roster, but this guards against a stale selection too.
  TeamSelectionState setCaptain(String side, String? playerId) {
    if (side == 'A') {
      if (playerId != null && !teamAPlayerIds.contains(playerId)) return this;
      return _copyWith(teamACaptainId: playerId ?? _unset);
    }
    if (playerId != null && !teamBPlayerIds.contains(playerId)) return this;
    return _copyWith(teamBCaptainId: playerId ?? _unset);
  }

  TeamSelectionState setViceCaptain(String side, String? playerId) {
    if (side == 'A') {
      if (playerId != null && !teamAPlayerIds.contains(playerId)) return this;
      return _copyWith(teamAViceCaptainId: playerId ?? _unset);
    }
    if (playerId != null && !teamBPlayerIds.contains(playerId)) return this;
    return _copyWith(teamBViceCaptainId: playerId ?? _unset);
  }

  TeamSelectionState setWicketKeeper(String side, String? playerId) {
    if (side == 'A') {
      if (playerId != null && !teamAPlayerIds.contains(playerId)) return this;
      return _copyWith(teamAWicketKeeperId: playerId ?? _unset);
    }
    if (playerId != null && !teamBPlayerIds.contains(playerId)) return this;
    return _copyWith(teamBWicketKeeperId: playerId ?? _unset);
  }

  /// Both teams need at least 1 player and a captain chosen before a
  /// match can be created. (The spec doesn't mandate a minimum squad size
  /// beyond "players playing", so this deliberately doesn't hardcode e.g.
  /// 11 — a friend-group game is commonly 6-a-side or fewer.) Vice
  /// captain/wicket keeper are tracked here for later but no longer
  /// collected in the create-match UI, so they're not required.
  bool get isValid =>
      teamAPlayerIds.isNotEmpty &&
      teamBPlayerIds.isNotEmpty &&
      teamACaptainId != null &&
      teamBCaptainId != null;

  /// Both sides must field the same number of players for the match to
  /// be fair — checked separately from [isValid] so the UI can surface a
  /// distinct "counts don't match" message rather than the generic one.
  bool get hasEqualTeamSizes => teamAPlayerIds.length == teamBPlayerIds.length;

  static const Object _unset = _Unset();

  TeamSelectionState _copyWith({
    Set<String>? teamAPlayerIds,
    Set<String>? teamBPlayerIds,
    Object? teamACaptainId = _passthrough,
    Object? teamAViceCaptainId = _passthrough,
    Object? teamAWicketKeeperId = _passthrough,
    Object? teamBCaptainId = _passthrough,
    Object? teamBViceCaptainId = _passthrough,
    Object? teamBWicketKeeperId = _passthrough,
  }) {
    String? resolve(Object? value, String? current) {
      if (identical(value, _passthrough)) return current;
      if (value is _Unset) return null;
      return value as String?;
    }

    return TeamSelectionState(
      teamAPlayerIds: teamAPlayerIds ?? this.teamAPlayerIds,
      teamBPlayerIds: teamBPlayerIds ?? this.teamBPlayerIds,
      teamACaptainId: resolve(teamACaptainId, this.teamACaptainId),
      teamAViceCaptainId: resolve(teamAViceCaptainId, this.teamAViceCaptainId),
      teamAWicketKeeperId: resolve(teamAWicketKeeperId, this.teamAWicketKeeperId),
      teamBCaptainId: resolve(teamBCaptainId, this.teamBCaptainId),
      teamBViceCaptainId: resolve(teamBViceCaptainId, this.teamBViceCaptainId),
      teamBWicketKeeperId: resolve(teamBWicketKeeperId, this.teamBWicketKeeperId),
    );
  }

  static const _passthrough = _Passthrough();
}

class _Passthrough {
  const _Passthrough();
}

class _Unset {
  const _Unset();
}
