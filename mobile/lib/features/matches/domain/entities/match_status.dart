enum MatchStatus {
  scheduled,
  tossPending,
  live,
  inningsBreak,
  completed,
  abandoned;

  static MatchStatus fromValue(String? value) {
    return MatchStatus.values.firstWhere(
      (s) => s.wireValue == value,
      orElse: () => MatchStatus.scheduled,
    );
  }

  String get wireValue => switch (this) {
    MatchStatus.scheduled => 'scheduled',
    MatchStatus.tossPending => 'toss_pending',
    MatchStatus.live => 'live',
    MatchStatus.inningsBreak => 'innings_break',
    MatchStatus.completed => 'completed',
    MatchStatus.abandoned => 'abandoned',
  };

  String get label => switch (this) {
    MatchStatus.scheduled => 'Scheduled',
    MatchStatus.tossPending => 'Toss pending',
    MatchStatus.live => 'Live',
    MatchStatus.inningsBreak => 'Innings break',
    MatchStatus.completed => 'Completed',
    MatchStatus.abandoned => 'Abandoned',
  };
}
