import 'package:flutter_test/flutter_test.dart';
import 'package:ta_clock/models/time_entry.dart';
import 'package:ta_clock/services/duration_calculator.dart';

void main() {
  group('DurationCalculator', () {
    test('startOfWeek honors Monday and Sunday configurations', () {
      // 2026-12-02 is a Wednesday.
      final wednesday = DateTime(2026, 12, 2, 14, 30);

      final mondayStart =
          DurationCalculator.startOfWeek(wednesday, DateTime.monday);
      expect(mondayStart, DateTime(2026, 11, 30));

      final sundayStart =
          DurationCalculator.startOfWeek(wednesday, DateTime.sunday);
      expect(sundayStart, DateTime(2026, 11, 29));
    });

    test('overlapDuration clips midnight-crossing sessions accurately', () {
      final entry = TimeEntry(
        id: 1,
        syncId: 'sync_overlap_1',
        checkedInAt: DateTime(2026, 11, 30, 22, 30),
        checkedOutAt: DateTime(2026, 12, 1, 2, 0),
        updatedAt: DateTime(2026, 12, 1, 2, 0),
      );

      final novStart = DurationCalculator.startOfMonth(DateTime(2026, 11, 15));
      final novEnd =
          DurationCalculator.endOfMonthExclusive(DateTime(2026, 11, 15));
      final decStart = DurationCalculator.startOfMonth(DateTime(2026, 12, 1));
      final decEnd =
          DurationCalculator.endOfMonthExclusive(DateTime(2026, 12, 1));

      expect(
        DurationCalculator.overlapDuration(entry, novStart, novEnd),
        const Duration(hours: 1, minutes: 30),
      );
      expect(
        DurationCalculator.overlapDuration(entry, decStart, decEnd),
        const Duration(hours: 2),
      );
    });

    test('formats HH:MM:SS, Xh YYm ZZs, and Xh Ym cleanly', () {
      expect(
        DurationCalculator.formatHms(
          const Duration(hours: 2, minutes: 5, seconds: 9),
        ),
        '02:05:09',
      );
      expect(
        DurationCalculator.formatTotalHms(
          const Duration(hours: 1, minutes: 2, seconds: 9),
        ),
        '1h 02m 09s',
      );
      expect(
        DurationCalculator.formatTotalHm(
          const Duration(hours: 118, minutes: 4),
        ),
        '118h 04m',
      );
    });

    test('milestoneForElapsed progresses 1m -> 10m -> 25m -> 1h -> 2h -> 1m', () {
      final s1 = DurationCalculator.milestoneForElapsed(
        const Duration(seconds: 30),
      );
      expect(s1.label, '1m');
      expect(s1.progress, closeTo(0.5, 0.001));
      expect(s1.cycle, 1);

      final s2 = DurationCalculator.milestoneForElapsed(
        const Duration(minutes: 6), // 1m + 5m into 10m lap
      );
      expect(s2.label, '10m');
      expect(s2.progress, closeTo(0.5, 0.001));

      final s3 = DurationCalculator.milestoneForElapsed(
        const Duration(minutes: 11), // 1m + 10m = start of 25m lap
      );
      expect(s3.label, '25m');
      expect(s3.progress, closeTo(0.0, 0.001));

      final s4 = DurationCalculator.milestoneForElapsed(
        const Duration(minutes: 36), // 1m + 10m + 25m = start of 1h lap
      );
      expect(s4.label, '1h');
      expect(s4.progress, closeTo(0.0, 0.001));

      final s5 = DurationCalculator.milestoneForElapsed(
        const Duration(minutes: 96), // +60m = start of 2h lap
      );
      expect(s5.label, '2h');
      expect(s5.progress, closeTo(0.0, 0.001));

      // After 3h 36m (216m), cycles back to 1m milestone.
      final loopBack = DurationCalculator.milestoneForElapsed(
        const Duration(minutes: 216, seconds: 15),
      );
      expect(loopBack.label, '1m');
      expect(loopBack.cycle, 2);
      expect(loopBack.progress, closeTo(0.25, 0.001));
    });
  });
}
