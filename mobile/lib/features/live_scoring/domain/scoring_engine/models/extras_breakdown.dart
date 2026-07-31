import 'package:meta/meta.dart';

@immutable
class ExtrasBreakdown {
  const ExtrasBreakdown({
    this.wides = 0,
    this.noBalls = 0,
    this.byes = 0,
    this.legByes = 0,
  });

  final int wides;
  final int noBalls;
  final int byes;
  final int legByes;

  int get total => wides + noBalls + byes + legByes;

  ExtrasBreakdown copyWith({
    int? wides,
    int? noBalls,
    int? byes,
    int? legByes,
  }) {
    return ExtrasBreakdown(
      wides: wides ?? this.wides,
      noBalls: noBalls ?? this.noBalls,
      byes: byes ?? this.byes,
      legByes: legByes ?? this.legByes,
    );
  }
}
