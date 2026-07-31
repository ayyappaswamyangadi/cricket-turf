/// Computes the same period-key format the Cloud Function
/// (firebase/functions/src/lib/statistics.ts) uses for `statistics/{docId}`
/// doc IDs, so the client can read "this week/month/year's" leaderboard
/// directly by key rather than needing a separate "list available
/// periods" query. Must stay in sync with the TS implementation — see
/// that file's own `isoWeekRange` for the canonical algorithm this
/// mirrors.
class PeriodKey {
  const PeriodKey._();

  static const String overall = 'overall';

  static String yearly(DateTime date) => '${date.year}';

  static String monthly(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}';

  /// ISO 8601 week (Monday-start), e.g. "2026-W31".
  static String weekly(DateTime date) {
    final d = DateTime.utc(date.year, date.month, date.day);
    final dayNum = d.weekday; // Monday=1..Sunday=7, already ISO-aligned
    final thursday = d.add(Duration(days: 4 - dayNum));
    final isoYear = thursday.year;
    final jan4 = DateTime.utc(isoYear, 1, 4);
    final jan4DayNum = jan4.weekday;
    final week1Monday = jan4.subtract(Duration(days: jan4DayNum - 1));
    final weekNumber =
        1 + (thursday.difference(week1Monday).inDays / 7).round();
    return '$isoYear-W${weekNumber.toString().padLeft(2, '0')}';
  }

  static String currentWeekly() => weekly(DateTime.now());
  static String currentMonthly() => monthly(DateTime.now());
  static String currentYearly() => yearly(DateTime.now());
}
