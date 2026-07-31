import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/statistics/domain/period_key.dart';

void main() {
  group('PeriodKey.weekly — must match the Cloud Function\'s isoWeekRange', () {
    // Same fixture dates as firebase/functions/src/lib/statistics.test.ts,
    // independently verified against the canonical ISO-8601 week algorithm.
    test('a mid-week date', () {
      expect(PeriodKey.weekly(DateTime.utc(2026, 7, 29)), '2026-W31');
    });

    test('a Sunday belongs to the week that started the preceding Monday', () {
      expect(PeriodKey.weekly(DateTime.utc(2026, 8, 2)), '2026-W31');
    });

    test('early January can belong to the previous ISO year\'s last week', () {
      expect(PeriodKey.weekly(DateTime.utc(2027, 1, 1)), '2026-W53');
    });

    test('late December can belong to next ISO year\'s week 1', () {
      expect(PeriodKey.weekly(DateTime.utc(2029, 12, 31)), '2030-W01');
    });
  });

  group('PeriodKey.monthly / yearly', () {
    test('formats with zero-padded month', () {
      expect(PeriodKey.monthly(DateTime.utc(2026, 7, 29)), '2026-07');
    });

    test('yearly is just the year', () {
      expect(PeriodKey.yearly(DateTime.utc(2026, 7, 29)), '2026');
    });
  });
}
