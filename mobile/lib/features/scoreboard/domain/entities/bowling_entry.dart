import 'package:meta/meta.dart';

@immutable
class BowlingEntry {
  const BowlingEntry({
    required this.playerId,
    required this.ballsBowled,
    required this.runsConceded,
    required this.wickets,
  });

  final String playerId;
  final int ballsBowled;
  final int runsConceded;
  final int wickets;

  int get overs => ballsBowled ~/ 6;
  int get ballsIntoOver => ballsBowled % 6;
  String get oversDisplay => '$overs.$ballsIntoOver';

  double get economy => ballsBowled == 0 ? 0 : runsConceded / (ballsBowled / 6);
}
