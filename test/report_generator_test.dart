import 'package:flutter_test/flutter_test.dart';
import 'package:ta_clock/models/period_report.dart';
import 'package:ta_clock/models/time_entry.dart';
import 'package:ta_clock/services/report_generator.dart';

void main() {
  test('ReportGenerator aggregates weekly buckets and metrics', () {
    final start = DateTime(2026, 11, 30); // Monday
    final end = DateTime(2026, 12, 7);

    final entries = [
      TimeEntry(
        id: 1,
        syncId: 'sync_1',
        checkedInAt: DateTime(2026, 11, 30, 9, 0),
        checkedOutAt: DateTime(2026, 11, 30, 12, 0),
        updatedAt: DateTime(2026, 11, 30, 12, 0),
      ),
      TimeEntry(
        id: 2,
        syncId: 'sync_2',
        checkedInAt: DateTime(2026, 12, 2, 14, 0),
        checkedOutAt: DateTime(2026, 12, 2, 16, 30),
        updatedAt: DateTime(2026, 12, 2, 16, 30),
      ),
    ];

    final report = ReportGenerator.buildFromEntries(
      frequency: PeriodFrequency.weekly,
      rangeStart: start,
      rangeEndExclusive: end,
      entries: entries,
    );

    expect(report.dailyBuckets.length, 7);
    expect(report.totalDuration, const Duration(hours: 5, minutes: 30));
    expect(report.sessionCount, 2);
    expect(report.activeDaysCount, 2);
    expect(report.dailyBuckets[0].duration, const Duration(hours: 3));
    expect(
      report.dailyBuckets[2].duration,
      const Duration(hours: 2, minutes: 30),
    );
  });

  test('ReportGenerator handles empty periods gracefully', () {
    final report = ReportGenerator.buildFromEntries(
      frequency: PeriodFrequency.monthly,
      rangeStart: DateTime(2026, 12, 1),
      rangeEndExclusive: DateTime(2027, 1, 1),
      entries: const [],
    );

    expect(report.dailyBuckets.length, 31);
    expect(report.totalDuration, Duration.zero);
    expect(report.sessionCount, 0);
    expect(report.activeDaysCount, 0);
    expect(report.averagePerSession, Duration.zero);
    expect(report.averagePerActiveDay, Duration.zero);
  });
}
